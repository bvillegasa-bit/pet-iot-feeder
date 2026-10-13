#pragma once

// ============================================================================
//  config.h - Configuración central del firmware PET-IoT Feeder (ESP32 DevKit V1)
// ----------------------------------------------------------------------------
//  Contiene: identidad del dispositivo, pinout EXACTO, parámetros de actuadores,
//  capacidades de depósitos, umbrales, intervalos de trabajo y contratos de
//  red (tópicos MQTT y rutas RTDB definidos en docs/arquitectura.md §5 y §6.1).
//
//  NOTA: los valores marcados como [CALIBRAR] deben ajustarse con el hardware
//        real siguiendo los pasos del README.
// ============================================================================

// ---------------------------------------------------------------------------
//  Identidad del dispositivo
//  OJO: DEVICE_ID debe coincidir con el deviceId usado por la app Flutter para
//       construir los tópicos y rutas RTDB.
// ---------------------------------------------------------------------------
#define DEVICE_ID   "petfeeder01"
#define FW_VERSION  "v1.0.0"
#define DEVICE_MODEL "pet-iot-feeder"

// ---------------------------------------------------------------------------
//  PINOUT EXACTO (no cambiar - definido en docs/arquitectura.md §7)
// ---------------------------------------------------------------------------
#define PIN_SERVO       18   // Servo MG996R (PWM LEDC 50 Hz, alimentación 5V externa)
#define PIN_PUMP        19   // MOSFET IRF520 -> bomba sumergible 5V (diodo 1N4007)
#define PIN_HX711_DT    25   // HX711 DT  (Data)
#define PIN_HX711_SCK   26   // HX711 SCK (Clock)
#define PIN_SONAR_TRIG  27   // JSN-SR04T V3.0 TRIG
#define PIN_SONAR_ECHO  14   // JSN-SR04T V3.0 ECHO (divisor 1k/2k -> 3.3V)

// ---------------------------------------------------------------------------
//  Actuador 1: Servo MG996R (dispensa comida)
// ---------------------------------------------------------------------------
#define SERVO_FREQ_HZ         50     // PWM estándar para servos
#define SERVO_MIN_PULSE_US    500    // ancho de pulso para 0 grados   [CALIBRAR]
#define SERVO_MAX_PULSE_US    2400   // ancho de pulso para 180 grados [CALIBRAR]
#define SERVO_ANGLE_CLOSED    0      // posición cerrada (compuerta bloqueada)
#define SERVO_ANGLE_OPEN      90     // posición abierta (deja caer comida) [CALIBRAR]
#define SERVO_OPEN_MS         700    // tiempo con compuerta abierta por porción [CALIBRAR]
#define SERVO_SETTLE_MS       400    // espera entre porciones (estabilizar)
#define SERVO_MAX_PORTIONS    10     // tope de porciones por comando manual

// ---------------------------------------------------------------------------
//  Actuador 2: Bomba 5V vía MOSFET IRF520 (dispensa agua)
// ---------------------------------------------------------------------------
#define PUMP_ACTIVE_HIGH      true   // true = HIGH enciende la bomba
#define PUMP_ML_PER_PORTION   50.0f  // mililitros equivalentes a 1 "porción"
#define PUMP_ML_PER_SECOND    30.0f  // caudal real de la bomba en ml/s  [CALIBRAR]
#define PUMP_MAX_SECONDS      20.0f  // tope de seguridad de encendido continuo
#define PUMP_MAX_PORTIONS     10     // tope de porciones por comando manual
#define PUMP_PRIMING_MS       250    // pequeño cebado inicial (evita golpe de ariete)

// ---------------------------------------------------------------------------
//  Depósitos y niveles
// ---------------------------------------------------------------------------
#define FOOD_TANK_CAPACITY_G  5000.0f  // capacidad del depósito de comida (g)
#define FOOD_PORTION_G        50.0f    // gramos estimados por porción       [CALIBRAR]
#define WATER_TANK_HEIGHT_MM  200.0f   // altura del depósito vacío (mm)
#define WATER_EMPTY_DIST_CM   20.0f    // distancia sensor->fondo con depósito VACÍO (cm)
#define WATER_MIN_DIST_CM     2.0f     // distancia mínima útil (depósito lleno)
#define LOW_LEVEL_PCT         20.0f    // umbral de nivel bajo (%)

// ---------------------------------------------------------------------------
//  Celda de carga HX711
// ---------------------------------------------------------------------------
#define HX711_CALIBRATION_FACTOR -7050.0f // factor de escala         [CALIBRAR]
#define HX711_SAMPLES            5        // muestras a promediar por lectura
#define HX711_TARE_ON_BOOT       true     // tarar automáticamente al arrancar

// ---------------------------------------------------------------------------
//  Sensor ultrasónico JSN-SR04T V3.0 (nivel de agua)
// ---------------------------------------------------------------------------
#define SONAR_TIMEOUT_US   30000UL  // timeout de pulseIn (~5 m máx.)
#define SONAR_SAMPLES      5        // muestras a promediar
#define SONAR_INVALID_CM   -1.0f    // valor centinela si la lectura falla

// ---------------------------------------------------------------------------
//  Intervalos de trabajo (todo basado en millis(); sin delays largos)
// ---------------------------------------------------------------------------
#define READ_INTERVAL_MS            5000UL   // lectura de sensores
#define TELEMETRY_INTERVAL_MS       5000UL   // publicación MQTT de telemetría
#define STATUS_INTERVAL_MS          15000UL  // publicación MQTT de estado/heartbeat
#define FIREBASE_READ_INTERVAL_MS   60000UL  // re-sincronizar horarios desde RTDB
#define RECONNECT_INTERVAL_MS       5000UL   // reintento WiFi/MQTT
#define SCHEDULER_CHECK_MS          30000UL  // revisión de horarios locales
#define SERIAL_BAUD                 115200

// ---------------------------------------------------------------------------
//  NTP (ejecución LOCAL de horarios - ADR-003)
// ---------------------------------------------------------------------------
#define NTP_SERVER1        "pool.ntp.org"
#define NTP_SERVER2        "time.google.com"
#define NTP_TZ_NAME        "America/Lima"          // zona horaria (informativo)
#define NTP_GMT_OFFSET_SEC (-5 * 3600)             // UTC-5 (sin horario de verano)
#define NTP_DST_OFFSET_SEC 0
#define NTP_SYNC_TIMEOUT_MS 20000UL                // espera máxima de sincronización

// ---------------------------------------------------------------------------
//  Contratos MQTT (docs/arquitectura.md §5)
// ---------------------------------------------------------------------------
#define TOPIC_CMD       "petiot/v1/" DEVICE_ID "/cmd"        // App -> ESP32
#define TOPIC_TELEMETRY "petiot/v1/" DEVICE_ID "/telemetry"  // ESP32 -> App
#define TOPIC_STATUS    "petiot/v1/" DEVICE_ID "/status"     // ESP32 -> App (retained + LWT)

#define MQTT_QOS        1
#define MQTT_KEEPALIVE  20

// ---------------------------------------------------------------------------
//  Contratos Firebase RTDB (docs/arquitectura.md §6.1)
//  Estructura: /devices/{deviceId}/state|schedules|events
// ---------------------------------------------------------------------------
#define RTDB_DEVICE_BASE  "/devices/" DEVICE_ID
#define RTDB_STATE_PATH   RTDB_DEVICE_BASE "/state"
#define RTDB_SCHEDULES_PATH RTDB_DEVICE_BASE "/schedules"
#define RTDB_EVENTS_PATH  RTDB_DEVICE_BASE "/events"

// Máximo de horarios que el firmware mantiene en memoria local.
#define MAX_SCHEDULES 16

// ---------------------------------------------------------------------------
//  Estados de dispositivo (contrato con la app: idle|dispensing|error|low)
// ---------------------------------------------------------------------------
#define STATE_IDLE       "idle"
#define STATE_DISPENSING "dispensing"
#define STATE_ERROR      "error"
#define STATE_LOW        "low"
