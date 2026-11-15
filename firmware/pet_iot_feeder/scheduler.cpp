// ============================================================================
//  scheduler.cpp - Horarios locales con NTP (idempotente, no bloqueante)
// ============================================================================

#include "scheduler.h"

#include <Preferences.h>
#include <time.h>

#include "config.h"

namespace Scheduler {

namespace {

Schedule schedules[MAX_SCHEDULES];
int scheduleCount_ = 0;

// Clave de idempotencia por horario: "YYYY-MM-DD:<scheduleId>".
// Evita disparar el mismo horario más de una vez al día, incluso tras un
// reinicio del ESP32 (se persiste en NVS con Preferences).
String lastFiredKey[MAX_SCHEDULES];

// NVS (Preferences) para persistir la idempotencia entre reinicios (US-710).
Preferences prefs;
bool prefsReady = false;
const char* PREFS_NAMESPACE = "petfeeder";  // <= 15 caracteres (límite NVS)
const char* PREFS_KEY_FIRED = "fired";      // <= 15 caracteres (límite NVS)

DispatchFn dispatchCb = nullptr;
unsigned long lastCheckMs = 0;
unsigned long lastWarnMs = 0;
bool ntpConfigured = false;

// Convierte tm_wday de C (0=Domingo..6=Sábado) a convención app (1=Lunes..7=Domingo).
int appDayOfWeek(int tmWday) {
  return (tmWday == 0) ? 7 : tmWday;
}

// Clave de idempotencia: "YYYY-MM-DD:<scheduleId>".
String buildFiredKey(const struct tm& t, const String& scheduleId) {
  char buf[16];
  int year = t.tm_year + 1900;
  int mon = t.tm_mon + 1;
  int day = t.tm_mday;
  if (year < 0) year = 0;
  if (year > 9999) year = 9999;
  if (mon < 1) mon = 1;
  if (mon > 12) mon = 12;
  if (day < 1) day = 1;
  if (day > 31) day = 31;
  snprintf(buf, sizeof(buf), "%04d-%02d-%02d", year, mon, day);
  return String(buf) + ":" + scheduleId;
}

// Índice del horario con ese id (o -1 si no existe en memoria).
int indexOfId(const String& id) {
  for (int i = 0; i < scheduleCount_; i++) {
    if (schedules[i].id == id) return i;
  }
  return -1;
}

// Serializa las claves a NVS: "scheduleId|YYYY-MM-DD" separadas por '\n'.
String serializeFired() {
  String out;
  for (int i = 0; i < scheduleCount_; i++) {
    const int colon = lastFiredKey[i].indexOf(':');
    if (colon <= 0) continue;
    out += schedules[i].id;
    out += '|';
    out += lastFiredKey[i].substring(0, colon);  // fecha YYYY-MM-DD
    out += '\n';
  }
  return out;
}

void persistFired() {
  if (!prefsReady) return;
  prefs.putString(PREFS_KEY_FIRED, serializeFired());
}

// Restaura las claves persistidas asignándolas a los horarios actuales por id
// (independiente del orden en el arreglo).
void restoreFired() {
  for (int i = 0; i < MAX_SCHEDULES; i++) lastFiredKey[i] = "";
  if (!prefsReady) return;

  const String data = prefs.getString(PREFS_KEY_FIRED, "");
  if (data.isEmpty()) return;

  int start = 0;
  const int len = (int)data.length();
  while (start < len) {
    int nl = data.indexOf('\n', start);
    if (nl < 0) nl = len;
    const String line = data.substring(start, nl);
    const int sep = line.indexOf('|');
    if (sep > 0) {
      const String id = line.substring(0, sep);
      const String date = line.substring(sep + 1);
      const int idx = indexOfId(id);
      if (idx >= 0) lastFiredKey[idx] = date + ":" + id;
    }
    start = nl + 1;
  }
}

// Dispara los actuadores correspondientes si el horario coincide ahora.
void evaluateSchedules() {
  struct tm now;
  if (!getLocalTime(now)) return;

  const int today = appDayOfWeek(now.tm_wday);

  for (int i = 0; i < scheduleCount_; i++) {
    Schedule& s = schedules[i];
    if (!s.enabled) continue;
    if (!s.days[today]) continue;
    if (now.tm_hour != s.hour || now.tm_min != s.minute) continue;

    // Idempotencia: no repetir el mismo horario el mismo día (fecha+scheduleId).
    const String firedKey = buildFiredKey(now, s.id);
    if (lastFiredKey[i] == firedKey) continue;

    lastFiredKey[i] = firedKey;
    persistFired();
    Serial.printf("[Scheduler] Disparando horario '%s' (%02d:%02d, target=%s).\n",
                  s.id.c_str(), s.hour, s.minute, s.target.c_str());
    if (dispatchCb != nullptr) dispatchCb(s);
  }
}

}  // namespace

void begin() {
  // NVS para la idempotencia de horarios (persistente entre reinicios, US-710).
  prefsReady = prefs.begin(PREFS_NAMESPACE, false /* read-write */);
  if (!prefsReady) {
    Serial.println("[Scheduler] AVISO: NVS no disponible; idempotencia solo en RAM.");
  }

  syncTime();
  lastCheckMs = millis();
  Serial.println("[Scheduler] NTP configurado; esperando hora válida...");
}

void syncTime() {
  configTime(NTP_GMT_OFFSET_SEC, NTP_DST_OFFSET_SEC, NTP_SERVER1, NTP_SERVER2);
  ntpConfigured = true;
}

bool timeSynced() {
  struct tm t;
  if (!getLocalTime(t)) return false;
  return (t.tm_year + 1900) >= 2020;
}

void loop() {
  const unsigned long now = millis();

  // Re-sincronización periódica si el reloj aún no es válido (requiere red).
  if (ntpConfigured && !timeSynced()) {
    if (now - lastCheckMs >= RECONNECT_INTERVAL_MS) {
      lastCheckMs = now;
      syncTime();
    }
    // Degradación explícita: sin hora NTP los horarios quedan suspendidos
    // (la ejecución local solo necesita NTP una vez; luego opera offline).
    if (now - lastWarnMs >= STATUS_INTERVAL_MS) {
      lastWarnMs = now;
      Serial.println("[Scheduler] Horarios suspendidos: hora NTP no sincronizada.");
    }
    return;
  }

  if (now - lastCheckMs < SCHEDULER_CHECK_MS) return;
  lastCheckMs = now;

  if (!timeSynced()) return;
  evaluateSchedules();
}

void setSchedules(const Schedule* incoming, int count) {
  if (count < 0) count = 0;
  if (count > MAX_SCHEDULES) count = MAX_SCHEDULES;
  for (int i = 0; i < count; i++) {
    schedules[i] = incoming[i];
  }
  scheduleCount_ = count;

  // Reconstruir las claves de idempotencia desde NVS, mapeadas por scheduleId
  // (así un cambio de orden en RTDB no provoca disparos duplicados).
  restoreFired();

  Serial.printf("[Scheduler] %d horario(s) cargados en memoria.\n", count);
}

int scheduleCount() {
  return scheduleCount_;
}

void setDispatchCallback(DispatchFn cb) {
  dispatchCb = cb;
}

bool getLocalTime(struct tm& out) {
  // Se invoca la versión global de Arduino (timeout 0 -> no bloqueante).
  return ::getLocalTime(&out, 0);
}

uint64_t epochMs() {
  time_t now = time(nullptr);
  return (uint64_t)now * 1000ULL;
}

}  // namespace Scheduler
