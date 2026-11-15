// ============================================================================
//  mqtt_helper.cpp - ImplementaciÃ³n MQTT (PubSubClient + ArduinoJson)
// ============================================================================

#include "mqtt_helper.h"

#include <ArduinoJson.h>
#include <PubSubClient.h>
#include <WiFi.h>
#include <math.h>

#include "config.h"
#include "scheduler.h"
#include "secrets.h"
#include "wifi_helper.h"

namespace MqttHelper {

namespace {

WiFiClient netClient;
PubSubClient mqtt(netClient);

CommandFn commandCb = nullptr;
unsigned long lastReconnectMs = 0;
unsigned long lastFailLogMs = 0;
bool warnedPlaceholderHost = false;

const char* mqttStateName(int state) {
  switch (state) {
    case MQTT_CONNECTED:               return "CONNECTED";
    case MQTT_CONNECT_BAD_PROTOCOL:    return "BAD_PROTOCOL";
    case MQTT_CONNECT_BAD_CLIENT_ID:   return "BAD_CLIENT_ID";
    case MQTT_CONNECT_UNAVAILABLE:     return "UNAVAILABLE";
    case MQTT_CONNECT_BAD_CREDENTIALS: return "BAD_CREDENTIALS";
    case MQTT_CONNECT_UNAUTHORIZED:    return "UNAUTHORIZED";
    case MQTT_CONNECT_FAILED:          return "CONNECT_FAILED";
    case MQTT_CONNECTION_TIMEOUT:      return "TIMEOUT";
    case MQTT_CONNECTION_LOST:         return "CONNECTION_LOST";
    case MQTT_DISCONNECTED:            return "DISCONNECTED";
    default:                           return "UNKNOWN";
  }
}

// --- Callback de suscripciÃ³n: parsea el comando y lo delega ---
void onMessage(char* topic, byte* payload, unsigned int length) {
  // Se copia el payload a un buffer terminado en NUL para ArduinoJson.
  char buf[256];
  unsigned int n = (length < sizeof(buf) - 1) ? length : sizeof(buf) - 1;
  memcpy(buf, payload, n);
  buf[n] = '\0';

  StaticJsonDocument<256> doc;
  DeserializationError err = deserializeJson(doc, buf);
  if (err) {
    Serial.printf("[MQTT] JSON invÃ¡lido en comando: %s\n", err.c_str());
    return;
  }

  // Formato preferido (app US-301/302):
  //   {"action":"dispense_food","grams":150,"portions":3,"target":"food",...}
  //   {"action":"dispense_water","ml":120,"portions":2,"target":"water",...}
  const char* action = doc["action"] | "";
  int portions = doc["portions"] | 0;

  // Cantidades configurables (gramos/ml) enviadas por la app.
  float grams = doc["grams"] | 0.0f;
  float ml = doc["ml"] | 0.0f;

  // Compatibilidad con docs §5: {"type":"dispense","target":"food","amount":50}
  // 'amount' se interpreta como gramos (comida) o mililitros (agua).
  if (strlen(action) == 0) {
    const char* type = doc["type"] | "";
    const char* target = doc["target"] | "";
    if (strcmp(type, "dispense") == 0) {
      action = (strcmp(target, "water") == 0) ? "dispense_water" : "dispense_food";
      const float amount = doc["amount"] | 0.0f;
      if (strcmp(target, "water") == 0) {
        ml = amount;
      } else {
        grams = amount;
      }
    }
  }

  if (strlen(action) == 0) {
    Serial.println("[MQTT] Comando sin 'action' válido; se ignora.");
    return;
  }

  const bool isWater = strcmp(action, "dispense_water") == 0 ||
                       strcmp(action, "water") == 0;

  // Deriva 'portions' desde la cantidad física si no viene explícita.
  if (portions <= 0) {
    if (isWater && ml > 0.0f) {
      portions = (int)lroundf(ml / PUMP_ML_PER_PORTION);
    } else if (!isWater && grams > 0.0f) {
      portions = (int)lroundf(grams / FOOD_PORTION_G);
    }
  }

  // Aplica topes de seguridad según el actuador.
  const int maxPortions = isWater ? PUMP_MAX_PORTIONS : SERVO_MAX_PORTIONS;
  if (portions <= 0) portions = 1;
  if (portions > maxPortions) portions = maxPortions;

  Serial.printf("[MQTT] Comando: action=%s portions=%d (g=%.1f ml=%.1f)\n",
                action, portions, grams, ml);
  if (commandCb != nullptr) commandCb(String(action), portions);
}

// --- ConexiÃ³n con LWT ---
bool reconnect() {
  if (!WifiHelper::isConnected()) return false;

  const String clientId = String("esp32_") + DEVICE_ID;

  // LWT: si el ESP32 se desconecta abruptamente, el broker publica esto
  // (retained) en .../status, permitiendo a la app detectar offline.
  const char* willMsg = "{\"online\":false,\"fw\":\"" "v1.0.0" "\"}";

  Serial.printf("[MQTT] Conectando a %s:%d (clientId=%s)...\n",
                MQTT_HOST, MQTT_PORT, clientId.c_str());
  // Si no hay credenciales configuradas se conecta de forma anónima (como la
  // app con broker.emqx.io). Si hay usuario, se envían usuario/password.
  bool ok;
  if (strlen(MQTT_USER) == 0) {
    ok = mqtt.connect(clientId.c_str(),
                      TOPIC_STATUS,
                      MQTT_QOS,
                      true,        // willRetain
                      willMsg);
  } else {
    ok = mqtt.connect(clientId.c_str(),
                      MQTT_USER,
                      MQTT_PASSWORD,
                      TOPIC_STATUS,
                      MQTT_QOS,
                      true,        // willRetain
                      willMsg);
  }
  if (ok) {
    Serial.printf("[MQTT] Conectado a %s:%d; suscrito a %s\n",
                  MQTT_HOST, MQTT_PORT, TOPIC_CMD);
    mqtt.subscribe(TOPIC_CMD, MQTT_QOS);
    const bool statusOk = publishStatus(STATE_IDLE);  // "online" retained
    Serial.printf("[MQTT] Estado online %s en %s (retained)\n",
                  statusOk ? "publicado" : "NO publicado", TOPIC_STATUS);
  } else {
    // Log throttled: el reintento ocurre cada MQTT_RECONNECT_INTERVAL_MS, pero
    // no conviene inundar el monitor serie cuando el broker es inalcanzable.
    if (millis() - lastFailLogMs >= MQTT_FAIL_LOG_INTERVAL_MS) {
      lastFailLogMs = millis();
      const int rc = mqtt.state();
      Serial.printf("[MQTT] Falló conexión a %s:%d rc=%d (%s). "
                    "Verifica host/puerto/credenciales (deben coincidir con la app).\n",
                    MQTT_HOST, MQTT_PORT, rc, mqttStateName(rc));
    }
  }
  return ok;
}

}  // namespace

void begin() {
  mqtt.setServer(MQTT_HOST, MQTT_PORT);
  mqtt.setCallback(onMessage);
  mqtt.setKeepAlive(MQTT_KEEPALIVE_SEC);
  mqtt.setBufferSize(512);

  Serial.printf("[MQTT] Broker configurado: %s:%d\n", MQTT_HOST, MQTT_PORT);
  if (String(MQTT_HOST).indexOf("example.com") >= 0) {
    warnedPlaceholderHost = true;
    Serial.println("[MQTT] AVISO: MQTT_HOST parece un placeholder. "
                   "Debe coincidir con el broker de la app (ej. broker.emqx.io:1883).");
  }
}

void loop() {
  // Sin WiFi no se intenta conectar: el socket fallaría y bloquearía el loop.
  if (!WifiHelper::isConnected()) {
    if (mqtt.connected()) mqtt.disconnect();
    return;
  }

  if (!mqtt.connected()) {
    if (millis() - lastReconnectMs >= MQTT_RECONNECT_INTERVAL_MS) {
      lastReconnectMs = millis();
      if (!warnedPlaceholderHost && String(MQTT_HOST).indexOf("example.com") >= 0) {
        warnedPlaceholderHost = true;
        Serial.println("[MQTT] AVISO: MQTT_HOST parece un placeholder.");
      }
      reconnect();
    }
    return;
  }
  mqtt.loop();
}

bool isConnected() {
  return mqtt.connected();
}

void setCommandCallback(CommandFn cb) {
  commandCb = cb;
}

bool publishTelemetry(float foodLevelPct,
                      float waterLevelPct,
                      float foodWeightG,
                      float waterDistCm,
                      const char* status) {
  if (!mqtt.connected()) return false;

  StaticJsonDocument<256> doc;
  doc["ts"] = Scheduler::epochMs();
  doc["foodLevel"] = serialized(String(foodLevelPct, 1));
  doc["waterLevel"] = serialized(String(waterLevelPct, 1));
  doc["foodWeight_g"] = serialized(String(foodWeightG, 1));
  doc["waterDist_cm"] = serialized(String(waterDistCm, 1));
  doc["status"] = status;

  char out[256];
  size_t len = serializeJson(doc, out, sizeof(out));
  return mqtt.publish(TOPIC_TELEMETRY, (const uint8_t*)out, len, false);
}

bool publishStatus(const char* status) {
  if (!mqtt.connected()) return false;

  StaticJsonDocument<256> doc;
  doc["online"] = true;
  doc["fw"] = "v1.0.0";
  doc["ip"] = WifiHelper::localIP();
  doc["rssi"] = WifiHelper::rssi();
  doc["status"] = status;
  doc["ts"] = Scheduler::epochMs();

  char out[256];
  size_t len = serializeJson(doc, out, sizeof(out));
  return mqtt.publish(TOPIC_STATUS, (const uint8_t*)out, len, true);  // retained
}

}  // namespace MqttHelper
