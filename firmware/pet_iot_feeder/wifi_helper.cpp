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
bool wasConnected = false;
wl_status_t lastStatus = WL_IDLE_STATUS;

const char* statusName(wl_status_t st) {
  switch (st) {
    case WL_IDLE_STATUS:     return "IDLE";
    case WL_NO_SSID_AVAIL:   return "NO_SSID";
    case WL_SCAN_COMPLETED:  return "SCAN_DONE";
    case WL_CONNECTED:       return "CONNECTED";
    case WL_CONNECT_FAILED:  return "CONNECT_FAILED";
    case WL_CONNECTION_LOST: return "CONNECTION_LOST";
    case WL_DISCONNECTED:    return "DISCONNECTED";
    default:                 return "UNKNOWN";
  }
}
}  // namespace

void begin() {
  // Modo estación. No llamamos a WiFi.waitForConnectResult() para no bloquear:
  // la asociación se completa en segundo plano y ensureConnected() la supervisa.
  WiFi.mode(WIFI_STA);
  WiFi.setAutoReconnect(true);
  // El ahorro de energía puede aumentar la latencia y provocar cortes MQTT.
  WiFi.setSleep(false);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  started = true;
  lastAttemptMs = millis();
  lastStatus = WiFi.status();
  Serial.printf("[WiFi] Conectando a \"%s\" (solo 2.4 GHz)...\n", WIFI_SSID);
}

void ensureConnected() {
  if (!started) return;

  const wl_status_t st = WiFi.status();

  // Diagnóstico ligero: solo imprime cuando el estado cambia.
  if (st != lastStatus) {
    Serial.printf("[WiFi] Estado: %s (%d)\n", statusName(st), (int)st);
    lastStatus = st;
  }

  if (st == WL_CONNECTED) {
    if (!wasConnected) {
      wasConnected = true;
      Serial.printf("[WiFi] Conectado. SSID=%s IP=%s RSSI=%d dBm gateway=%s\n",
                    WiFi.SSID().c_str(),
                    WiFi.localIP().toString().c_str(),
                    WiFi.RSSI(),
                    WiFi.gatewayIP().toString().c_str());
    }
    return;
  }

  if (wasConnected) {
    wasConnected = false;
    Serial.println("[WiFi] Conexión perdida; reconectando en segundo plano.");
  }

  // No forzamos disconnect()/begin() cada 5 s: eso aborta una asociación que
  // puede estar en curso. Se espera un intervalo mayor y se prefiere
  // reconnect(), dejando que setAutoReconnect(true) haga su trabajo.
  if (millis() - lastAttemptMs < WIFI_RETRY_INTERVAL_MS) return;
  lastAttemptMs = millis();

  if (st == WL_NO_SSID_AVAIL || st == WL_CONNECT_FAILED) {
    Serial.printf("[WiFi] Reintentando begin() (estado=%s)...\n", statusName(st));
    WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  } else {
    Serial.printf("[WiFi] Reintentando reconnect() (estado=%s)...\n", statusName(st));
    WiFi.reconnect();
  }
}

void loop() {
  ensureConnected();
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
