// ============================================================================
//  firebase_helper.cpp - Implementación con Firebase-ESP-Client (mobizt 4.x)
// ============================================================================

#include "firebase_helper.h"

#include <Firebase_ESP_Client.h>
#include <addons/RTDBHelper.h>   // printResult() (debug)
#include <addons/TokenHelper.h>  // tokenStatusCallback()
#include <math.h>                // lroundf()

#include "config.h"
#include "secrets.h"
#include "wifi_helper.h"

namespace FirebaseHelper {

namespace {

FirebaseData fbdo;
FirebaseAuth auth;
FirebaseConfig config;

// 'started' se escribe desde la tarea de init (firebaseInitTask) y se lee desde
// loop(); volatile evita que el compilador lo cachee entre núcleos.
volatile bool started = false;

// Motivo legible para diagnósticos cuando isReady() es false.
const char* notReadyReason() {
  if (!started) return "cliente Firebase no inicializado";
  if (!WifiHelper::isConnected()) return "WiFi no conectado";
  if (!Firebase.ready()) return "token/RTDB no listo (autenticando)";
  return "listo";
}

// --- Parseo de un horario individual (objeto JSON) ---
// Devuelve true si logró reconstruir un horario utilizable.
bool parseSchedule(const String& id, const String& raw, Schedule& out) {
  FirebaseJson js;
  js.setJsonData(raw);
  FirebaseJsonData d;

  out.id = id;
  out.enabled = true;
  out.target = "both";
  out.hour = -1;
  out.minute = -1;
  out.portionsFood = 0;
  out.portionsWater = 0;
  out.amountG = 0;
  out.amountMl = 0;
  for (int i = 0; i < 8; i++) out.days[i] = false;

  // enabled (por defecto true)
  if (js.get(d, "enabled") && d.success) out.enabled = d.boolValue;

  // target: both | food | water
  if (js.get(d, "target") && d.success && d.stringValue.length() > 0) {
    out.target = d.stringValue;
  }

  // Hora: primer intento con "time" ("HH:MM"); si no, hour/minute.
  bool haveTime = false;
  if (js.get(d, "time") && d.success && d.stringValue.length() >= 4) {
    const String t = d.stringValue;
    const int colon = t.indexOf(':');
    if (colon > 0) {
      out.hour = t.substring(0, colon).toInt();
      out.minute = t.substring(colon + 1).toInt();
      haveTime = true;
    }
  }
  if (!haveTime) {
    if (js.get(d, "hour") && d.success) out.hour = d.intValue;
    if (js.get(d, "minute") && d.success) out.minute = d.intValue;
    haveTime = (out.hour >= 0 && out.minute >= 0);
  }
  if (!haveTime) return false;

  // Cantidades: contrato app (foodAmount_g / waterAmount_ml).
  if (js.get(d, "foodAmount_g") && d.success) out.amountG = d.doubleValue;
  if (js.get(d, "waterAmount_ml") && d.success) out.amountMl = d.doubleValue;

  // Porciones: si vienen explícitas se usan; si no, se derivan de las cantidades.
  if (js.get(d, "portions") && d.success) {
    out.portionsFood = d.intValue;
    out.portionsWater = d.intValue;
  } else {
    out.portionsFood = (int)lroundf(out.amountG / FOOD_PORTION_G);
    out.portionsWater = (int)lroundf(out.amountMl / PUMP_ML_PER_PORTION);
  }
  if (out.portionsFood < 1) out.portionsFood = 1;
  if (out.portionsWater < 1) out.portionsWater = 1;

  // days: [1..7] (1=Lunes .. 7=Domingo). Por defecto, todos los días.
  FirebaseJsonArray arr;
  bool haveDays = false;
  if (js.get(d, "days") && d.success) {
    d.getArray(arr);
    for (size_t i = 0; i < arr.size(); i++) {
      FirebaseJsonData dd;
      arr.get(dd, i);
      int day = dd.intValue;
      if (day >= 1 && day <= 7) {
        out.days[day] = true;
        haveDays = true;
      }
    }
  }
  if (!haveDays) {
    for (int i = 1; i <= 7; i++) out.days[i] = true;
  }

  return true;
}

}  // namespace

// IMPORTANTE: llamar desde una tarea dedicada con pila amplia (ver
// firebaseInitTask en pet_iot_feeder.ino). El handshake TLS consume mucha pila
// y desborda el loopTask; no invocar este método directamente desde loop().
void begin() {
  Serial.printf("[Firebase] Configurando cliente (DB=%s)...\n",
                FIREBASE_DATABASE_URL);
  config.api_key = FIREBASE_API_KEY;
  config.database_url = FIREBASE_DATABASE_URL;

  // Autenticación con usuario de servicio (email/password de Firebase Auth).
  auth.user.email = FIREBASE_USER_EMAIL;
  auth.user.password = FIREBASE_USER_PASSWORD;

  // Callback de estado del token (renovación automática).
  config.token_status_callback = tokenStatusCallback;

  Serial.println("[Firebase] Firebase.begin(): solicitando token (WiFi ya validado)...");
  Firebase.begin(&config, &auth);
  Serial.println("[Firebase] Firebase.begin() retornó; esperando token/RTDB...");

  // La gestión de Wi-Fi la realiza WifiHelper, por lo que no delegamos la
  // reconexión al SDK (evita dos manejadores compitiendo por la interfaz).
  Firebase.reconnectWiFi(false);

  started = true;
  Serial.println("[Firebase] Cliente inicializado (esperando token...).");
}

void loop() {
  // El SDK gestiona token y reconexión internamente; nada periódico por ahora.
}

bool isReady() {
  // Sin WiFi no se consulta Firebase.ready(): evita estados engañosos y
  // llamadas HTTPS que quedarían bloqueadas esperando la interfaz.
  if (!started) return false;
  if (!WifiHelper::isConnected()) return false;
  return Firebase.ready();
}

int readSchedules(Schedule* out, int maxCount) {
  if (!isReady()) {
    Serial.printf("[Firebase] readSchedules omitido: %s.\n", notReadyReason());
    return 0;
  }
  if (out == nullptr || maxCount < 1) return 0;

  if (!Firebase.RTDB.getJSON(&fbdo, RTDB_SCHEDULES_PATH)) {
    Serial.printf("[Firebase] Error leyendo schedules: %s\n", fbdo.errorReason().c_str());
    return 0;
  }

  FirebaseJson* json = fbdo.to<FirebaseJson*>();
  if (json == nullptr) return 0;

  int count = 0;
  // Iteración sobre las claves del objeto JSON (scheduleId -> objeto).
  size_t len = json->iteratorBegin();
  String key;
  String value;
  int type = 0;
  for (size_t i = 0; i < len && count < maxCount; i++) {
    json->iteratorGet(i, type, key, value);
    if (parseSchedule(key, value, out[count])) {
      count++;
    }
  }
  json->iteratorEnd();

  Serial.printf("[Firebase] Horarios leídos: %d\n", count);
  return count;
}

bool writeState(float foodLevelPct,
                float waterLevelPct,
                float foodWeightG,
                float waterDistCm,
                const char* status,
                bool online) {
  if (!isReady()) {
    Serial.printf("[Firebase] writeState omitido: %s.\n", notReadyReason());
    return false;
  }

  FirebaseJson json;
  json.set("foodLevel", (double)foodLevelPct);
  json.set("waterLevel", (double)waterLevelPct);
  json.set("foodWeight_g", (double)foodWeightG);
  json.set("waterDist_cm", (double)waterDistCm);
  json.set("status", status);
  json.set("online", online);
  json.set("lastSeen", (double)Scheduler::epochMs());

  bool ok = Firebase.RTDB.setJSON(&fbdo, RTDB_STATE_PATH, &json);
  if (!ok) {
    Serial.printf("[Firebase] writeState falló: %s\n", fbdo.errorReason().c_str());
  }
  return ok;
}

bool logEvent(const char* type,
              float amountG,
              float amountMl,
              const char* origin,
              const char* detail,
              bool success) {
  if (!isReady()) {
    Serial.printf("[Firebase] logEvent omitido: %s.\n", notReadyReason());
    return false;
  }

  const uint64_t ts = Scheduler::epochMs();  // epoch ms UTC
  // eventId único por timestamp + contador (evita colisiones en el mismo ms).
  // Se formatea con snprintf para no depender de un constructor de String para
  // enteros de 64 bits (portabilidad entre versiones del core ESP32).
  static uint32_t seq = 0;
  char idbuf[32];
  snprintf(idbuf, sizeof(idbuf), "%llu_%lu",
           (unsigned long long)ts, (unsigned long)seq++);
  const String eventId(idbuf);

  FirebaseJson json;
  json.set("type", type);
  json.set("origin", origin);
  json.set("timestamp", (double)ts);
  json.set("amount_g", (double)amountG);
  json.set("amount_ml", (double)amountMl);
  json.set("detail", detail);
  json.set("success", success);

  const String path = String(RTDB_EVENTS_PATH) + "/" + eventId;
  bool ok = Firebase.RTDB.setJSON(&fbdo, path.c_str(), &json);
  if (!ok) {
    Serial.printf("[Firebase] logEvent falló: %s\n", fbdo.errorReason().c_str());
  }
  return ok;
}

bool readOwnerUid(String& out) {
  if (!isReady()) {
    Serial.printf("[Firebase] readOwnerUid omitido: %s.\n", notReadyReason());
    return false;
  }
  const String path = String(RTDB_DEVICE_BASE) + "/info/ownerUid";
  if (Firebase.RTDB.getString(&fbdo, path.c_str())) {
    out = fbdo.stringData();
    return true;
  }
  return false;
}

}  // namespace FirebaseHelper
