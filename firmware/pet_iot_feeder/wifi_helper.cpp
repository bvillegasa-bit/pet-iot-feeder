// ============================================================================
//  wifi_helper.cpp - Implementación de la conexión Wi-Fi no bloqueante
// ============================================================================

#include "wifi_helper.h"

#include <WiFi.h>

#include "config.h"
#include "secrets.h"

namespace WifiHelper {

namespace {
unsigned long lastAttemptMs = 0;
bool started = false;
}  // namespace

void begin() {
  // Modo estación. No llamamos a WiFi.waitForConnectResult() para no bloquear:
  // la asociación se completa en segundo plano y loop() la supervisa.
  WiFi.mode(WIFI_STA);
  WiFi.setAutoReconnect(true);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  started = true;
  lastAttemptMs = millis();
  Serial.printf("[WiFi] Conectando a \"%s\"...\n", WIFI_SSID);
}

void loop() {
  if (!started) return;

  if (WiFi.status() == WL_CONNECTED) return;

  // Reintento espaciado sin bloquear el resto de tareas.
  if (millis() - lastAttemptMs >= RECONNECT_INTERVAL_MS) {
    lastAttemptMs = millis();
    Serial.println("[WiFi] Reintentando conexión...");
    WiFi.disconnect();
    WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  }
}

bool isConnected() {
  return WiFi.status() == WL_CONNECTED;
}

String localIP() {
  if (!isConnected()) return String("");
  return WiFi.localIP().toString();
}

int32_t rssi() {
  if (!isConnected()) return 0;
  return WiFi.RSSI();
}

}  // namespace WifiHelper
