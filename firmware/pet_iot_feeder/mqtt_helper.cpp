// ============================================================================
//  mqtt_helper.cpp - ImplementaciÃ³n MQTT (PubSubClient + ArduinoJson)
// ============================================================================

#include "mqtt_helper.h"

#include <ArduinoJson.h>
#include <PubSubClient.h>
#include <WiFi.h>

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

  // Formato solicitado por la app: {"action":"dispense_food","portions":1}
  const char* action = doc["action"] | "";
  int portions = doc["portions"] | 0;

  // Compatibilidad con docs Â§5: {"type":"dispense","target":"food","amount":50}
  if (strlen(action) == 0) {
    const char* type = doc["type"] | "";
    const char* target = doc["target"] | "";
    if (strcmp(type, "dispense") == 0) {
      action = (strcmp(target, "food") == 0) ? "dispense_food" : "dispense_water";
      if (portions <= 0) portions = 1;  // amount se interpreta en el actuador
    }
  }

  if (strlen(action) == 0) {
    Serial.println("[MQTT] Comando sin 'action' vÃ¡lido; se ignora.");
    return;
  }
  if (portions <= 0) portions = 1;

  Serial.printf("[MQTT] Comando recibido: action=%s portions=%d\n", action, portions);
  if (commandCb != nullptr) commandCb(String(action), portions);
}

// --- ConexiÃ³n con LWT ---
bool reconnect() {
  if (!WifiHelper::isConnected()) return false;

  const String clientId = String("esp32_") + DEVICE_ID;

  // LWT: si el ESP32 se desconecta abruptamente, el broker publica esto
  // (retained) en .../status, permitiendo a la app detectar offline.
  const char* willMsg = "{\"online\":false,\"fw\":\"" "v1.0.0" "\"}";

  Serial.print("[MQTT] Conectando al broker...");
  bool ok = mqtt.connect(clientId.c_str(),
                         MQTT_USER,
                         MQTT_PASSWORD,
                         TOPIC_STATUS,
                         MQTT_QOS,
                         true,        // willRetain
                         willMsg);
  if (ok) {
    Serial.println(" OK");
    mqtt.subscribe(TOPIC_CMD, MQTT_QOS);
    publishStatus(STATE_IDLE);  // "online" retained
  } else {
    Serial.printf(" fallo (rc=%d)\n", mqtt.state());
  }
  return ok;
}

}  // namespace

void begin() {
  mqtt.setServer(MQTT_HOST, MQTT_PORT);
  mqtt.setCallback(onMessage);
  mqtt.setKeepAlive(MQTT_KEEPALIVE);
  mqtt.setBufferSize(512);
}

void loop() {
  if (!WifiHelper::isConnected()) return;

  if (!mqtt.connected()) {
    if (millis() - lastReconnectMs >= RECONNECT_INTERVAL_MS) {
      lastReconnectMs = millis();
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
