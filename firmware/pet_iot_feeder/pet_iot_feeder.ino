// ============================================================================
//  pet_iot_feeder.ino - Firmware principal PET-IoT Feeder (ESP32 DevKit V1)
// ----------------------------------------------------------------------------
//  Orquesta:
//    - Conexión Wi-Fi y MQTT (no bloqueantes).
//    - Lectura periódica de sensores (HX711 / JSN-SR04T).
//    - Publicación de telemetría MQTT y persistencia de estado en RTDB.
//    - Ejecución LOCAL de horarios (NTP) con registro de eventos en RTDB.
//    - Recepción de comandos MQTT (dispensación manual) -> actuadores.
//
//  Patrón de loop(): no bloqueante, tareas periódicas por millis().
// ============================================================================

#include "config.h"
#include "secrets.h"  // copiar de secrets.example.h y rellenar (NO commitear)

#include "actuators.h"
#include "firebase_helper.h"
#include "mqtt_helper.h"
#include "scheduler.h"
#include "sensors.h"
#include "wifi_helper.h"

// ---------------------------------------------------------------------------
//  Tareas periódicas (marcas de tiempo)
// ---------------------------------------------------------------------------
static unsigned long lastReadMs = 0;
static unsigned long lastTelemetryMs = 0;
static unsigned long lastStatusMs = 0;
static unsigned long lastFbReadMs = 0;
static bool schedulesLoaded = false;

// --- Inicialización de Firebase en una tarea FreeRTOS dedicada --------------
// El handshake TLS de Firebase (BearSSL, Firebase-ESP-Client 4.4.14) consume
// mucha pila y desborda el loopTask incluso con 32 KB ("Stack canary watchpoint
// triggered (loopTask)"). Por eso FirebaseHelper::begin() NO se llama desde
// loop(): se ejecuta en una tarea propia con pila amplia y aislada.
// Nota Arduino-ESP32: xTaskCreate* recibe la profundidad de pila en BYTES
// (no en palabras), a diferencia del FreeRTOS "vanilla". 32768 = 32 KB.
#define FIREBASE_INIT_TASK_STACK 32768  // bytes: handshake TLS
#define FIREBASE_INIT_TASK_PRIO  1

static volatile bool firebaseInitStarted = false;  // tarea ya lanzada (una vez)
static volatile bool firebaseInitDone = false;     // begin() terminó

static void firebaseInitTask(void* /*pvParameters*/) {
  Serial.printf("[Firebase] Tarea de init iniciada (stack=%u bytes)\n",
                (unsigned)FIREBASE_INIT_TASK_STACK);
  FirebaseHelper::begin();
  Serial.println("[Firebase] begin() finalizado");
  firebaseInitDone = true;
  vTaskDelete(NULL);
}

// Evento de dispensación manual pendiente de registrar/refrescar en RTDB.
// Se difiere para NO ejecutar peticiones HTTPS bloqueantes dentro del callback
// de MQTT (que debe retornar rápido para no perder el keepalive).
static bool manualEventPending = false;
static char manualEventType[20] = {0};
static float manualEventAmountG = 0.0f;
static float manualEventAmountMl = 0.0f;

// ---------------------------------------------------------------------------
//  Estado legible para telemetría/RTDB
// ---------------------------------------------------------------------------
static const char* currentStatus() {
  if (Actuators::isBusy()) return STATE_DISPENSING;
  if (Sensors::foodLevelPct() < LOW_LEVEL_PCT ||
      Sensors::waterLevelPct() < LOW_LEVEL_PCT) {
    return STATE_LOW;
  }
  return STATE_IDLE;
}

// ---------------------------------------------------------------------------
//  Callback: comando MQTT recibido (dispensación manual desde la app)
// ---------------------------------------------------------------------------
static void onMqttCommand(const String& action, int portions) {
  // El callback solo dispara el actuador y marca un evento pendiente;
  // el registro en RTDB se realiza luego, en loop() (no bloqueante).
  if (action == "dispense_food") {
    if (Actuators::dispenseFood(portions)) {
      strncpy(manualEventType, "dispense_food", sizeof(manualEventType) - 1);
      manualEventAmountG = portions * FOOD_PORTION_G;
      manualEventAmountMl = 0.0f;
      manualEventPending = true;
    }
  } else if (action == "dispense_water") {
    if (Actuators::dispenseWater(portions)) {
      strncpy(manualEventType, "dispense_water", sizeof(manualEventType) - 1);
      manualEventAmountG = 0.0f;
      manualEventAmountMl = portions * PUMP_ML_PER_PORTION;
      manualEventPending = true;
    }
  } else {
    Serial.printf("[APP] Acción no soportada: %s\n", action.c_str());
    return;
  }
  // Refrescar estado por MQTT (rápido, no bloquea).
  MqttHelper::publishStatus(currentStatus());
}

// ---------------------------------------------------------------------------
//  Procesa el evento manual pendiente (llamado desde loop())
// ---------------------------------------------------------------------------
static void flushManualEvent() {
  if (!manualEventPending) return;
  manualEventPending = false;

  FirebaseHelper::logEvent(manualEventType,
                           manualEventAmountG, manualEventAmountMl,
                           "manual_app", "Comando manual MQTT", true);
  FirebaseHelper::writeState(Sensors::foodLevelPct(),
                             Sensors::waterLevelPct(),
                             Sensors::foodWeightG(),
                             Sensors::waterDistanceCm(),
                             currentStatus(), true);
}

// ---------------------------------------------------------------------------
//  Callback: horario local disparado (ADR-003)
// ---------------------------------------------------------------------------
static void onScheduleDispatch(const Schedule& s) {
  const bool doFood = (s.target == "food" || s.target == "both");
  const bool doWater = (s.target == "water" || s.target == "both");

  if (doFood) {
    if (Actuators::dispenseFood(s.portionsFood)) {
      FirebaseHelper::logEvent("dispense_food",
                               s.portionsFood * FOOD_PORTION_G, 0.0f,
                               "local_schedule", s.id.c_str(), true);
    }
  }
  if (doWater) {
    // Si la comida sigue dispensándose, la bomba se rechaza (una a la vez);
    // se reintentará en la siguiente revisión del minuto si aún aplica.
    if (Actuators::dispenseWater(s.portionsWater)) {
      FirebaseHelper::logEvent("dispense_water",
                               0.0f, s.portionsWater * PUMP_ML_PER_PORTION,
                               "local_schedule", s.id.c_str(), true);
    }
  }
  MqttHelper::publishStatus(currentStatus());
}

// ---------------------------------------------------------------------------
//  Registro de eventos de nivel bajo (con protección anti-spam básica)
// ---------------------------------------------------------------------------
static void checkLowLevels(float foodPct, float waterPct) {
  static bool foodLowReported = false;
  static bool waterLowReported = false;

  if (foodPct < LOW_LEVEL_PCT && !foodLowReported) {
    foodLowReported = true;
    FirebaseHelper::logEvent("low_food", 0.0f, 0.0f, "system",
                             "Nivel de comida bajo", true);
  } else if (foodPct >= LOW_LEVEL_PCT) {
    foodLowReported = false;
  }

  if (waterPct < LOW_LEVEL_PCT && !waterLowReported) {
    waterLowReported = true;
    FirebaseHelper::logEvent("low_water", 0.0f, 0.0f, "system",
                             "Nivel de agua bajo", true);
  } else if (waterPct >= LOW_LEVEL_PCT) {
    waterLowReported = false;
  }
}

// ---------------------------------------------------------------------------
//  Sincronización de horarios desde Firebase RTDB -> scheduler local
// ---------------------------------------------------------------------------
static void reloadSchedules() {
  if (!FirebaseHelper::isReady()) return;

  static Schedule buffer[MAX_SCHEDULES];
  const int n = FirebaseHelper::readSchedules(buffer, MAX_SCHEDULES);
  Scheduler::setSchedules(buffer, n);
  schedulesLoaded = true;
}

// ===========================================================================
//  setup()
// ===========================================================================
void setup() {
  Serial.begin(SERIAL_BAUD);
  delay(200);  // margen para abrir el monitor serie (único delay de arranque)
  Serial.println();
  Serial.println("========================================");
  Serial.printf(" PET-IoT Feeder - deviceId=%s fw=%s\n", DEVICE_ID, "v1.0.0");
  Serial.println("========================================");

  // Orden de inicialización
  WifiHelper::begin();          // red (no bloqueante)
  Sensors::begin();             // HX711 + JSN-SR04T
  Actuators::begin();           // servo + bomba (apagados)
  Scheduler::begin();           // NTP + horarios locales

  MqttHelper::begin();
  MqttHelper::setCommandCallback(onMqttCommand);
  Scheduler::setDispatchCallback(onScheduleDispatch);

  // NOTA: FirebaseHelper::begin() NO se llama aquí. Puede bloquear solicitando
  // el token/TLS y dejaría el arranque sin WiFi. Se inicia en loop() cuando
  // WifiHelper confirma IP (ver más abajo).

  // Primera lectura de sensores para tener estado inicial.
  Sensors::read();

  Serial.println("[Boot] Esperando WiFi para iniciar MQTT y Firebase...");
}

// ===========================================================================
//  loop() - no bloqueante, tareas periódicas
// ===========================================================================
void loop() {
  const unsigned long now = millis();

  // 1) Red y MQTT (reconexión gestionada internamente)
  WifiHelper::ensureConnected();
  MqttHelper::loop();

  // 1b) Firebase se inicializa solo cuando hay WiFi confirmado, en una tarea
  //     dedicada (pila amplia) para no desbordar el loopTask durante el TLS.
  //     Así el begin() tampoco bloquea el arranque sin red.
  if (!firebaseInitStarted && WifiHelper::isConnected()) {
    firebaseInitStarted = true;
    Serial.printf("[Firebase] Iniciando cliente (WiFi OK, IP=%s)\n",
                  WifiHelper::localIP().c_str());
    const BaseType_t created = xTaskCreatePinnedToCore(
        firebaseInitTask, "fb_init", FIREBASE_INIT_TASK_STACK, nullptr,
        FIREBASE_INIT_TASK_PRIO, nullptr, 1 /* APP_CPU */);
    if (created != pdPASS) {
      Serial.println("[Firebase] ERROR: no se pudo crear la tarea de init");
      firebaseInitStarted = false;  // reintentar en el próximo ciclo
    }
  }

  // 2) Máquinas de estado de actuadores
  Actuators::loop();

  // 3) Scheduler local (chequeo cada 30 s, idempotente)
  Scheduler::loop();

  // 3b) Registrar evento de comando manual (diferido, sin bloquear el callback)
  if (manualEventPending && FirebaseHelper::isReady()) {
    flushManualEvent();
  }

  // 4) Lectura de sensores
  if (now - lastReadMs >= READ_INTERVAL_MS) {
    lastReadMs = now;
    Sensors::read();
  }

  // 5) Sincronización de horarios desde RTDB (al inicio y periódicamente)
  if (FirebaseHelper::isReady() &&
      (!schedulesLoaded || now - lastFbReadMs >= FIREBASE_READ_INTERVAL_MS)) {
    lastFbReadMs = now;
    reloadSchedules();
  }

  // 6) Telemetría MQTT + persistencia de estado en RTDB
  if (now - lastTelemetryMs >= TELEMETRY_INTERVAL_MS) {
    lastTelemetryMs = now;

    const float foodPct = Sensors::foodLevelPct();
    const float waterPct = Sensors::waterLevelPct();
    const char* status = currentStatus();

    MqttHelper::publishTelemetry(foodPct, waterPct,
                                 Sensors::foodWeightG(),
                                 Sensors::waterDistanceCm(),
                                 status);

    FirebaseHelper::writeState(foodPct, waterPct,
                               Sensors::foodWeightG(),
                               Sensors::waterDistanceCm(),
                               status, true);

    checkLowLevels(foodPct, waterPct);
  }

  // 7) Heartbeat de estado MQTT (retained)
  if (now - lastStatusMs >= STATUS_INTERVAL_MS) {
    lastStatusMs = now;
    MqttHelper::publishStatus(currentStatus());
  }
}
