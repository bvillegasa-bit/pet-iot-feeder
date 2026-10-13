// ============================================================================
//  scheduler.cpp - Horarios locales con NTP (idempotente, no bloqueante)
// ============================================================================

#include "scheduler.h"

#include <time.h>

#include "config.h"

namespace Scheduler {

namespace {

Schedule schedules[MAX_SCHEDULES];
int scheduleCount_ = 0;

// Clave de "último disparo" por horario: "YYYYMMDD-HH:MM" para evitar
// disparar dos veces el mismo minuto (idempotencia).
String lastFiredKey[MAX_SCHEDULES];

DispatchFn dispatchCb = nullptr;
unsigned long lastCheckMs = 0;
bool ntpConfigured = false;

// Convierte tm_wday de C (0=Domingo..6=Sábado) a convención app (1=Lunes..7=Domingo).
int appDayOfWeek(int tmWday) {
  return (tmWday == 0) ? 7 : tmWday;
}

String buildFiredKey(const struct tm& t) {
  char buf[24];
  snprintf(buf, sizeof(buf), "%04d%02d%02d-%02d:%02d",
           t.tm_year + 1900, t.tm_mon + 1, t.tm_mday, t.tm_hour, t.tm_min);
  return String(buf);
}

// Dispara los actuadores correspondientes si el horario coincide ahora.
void evaluateSchedules() {
  struct tm now;
  if (!getLocalTime(now)) return;

  const int today = appDayOfWeek(now.tm_wday);
  const String currentKey = buildFiredKey(now);

  for (int i = 0; i < scheduleCount_; i++) {
    Schedule& s = schedules[i];
    if (!s.enabled) continue;
    if (!s.days[today]) continue;
    if (now.tm_hour != s.hour || now.tm_min != s.minute) continue;

    // Idempotencia: no repetir el mismo disparo dentro del mismo minuto.
    if (lastFiredKey[i] == currentKey) continue;

    lastFiredKey[i] = currentKey;
    Serial.printf("[Scheduler] Disparando horario '%s' (%02d:%02d, target=%s).\n",
                  s.id.c_str(), s.hour, s.minute, s.target.c_str());
    if (dispatchCb != nullptr) dispatchCb(s);
  }
}

}  // namespace

void begin() {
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
  // Re-sincronización periódica si el reloj aún no es válido.
  if (ntpConfigured && !timeSynced()) {
    if (millis() - lastCheckMs >= RECONNECT_INTERVAL_MS) {
      lastCheckMs = millis();
      syncTime();
    }
  }

  if (millis() - lastCheckMs < SCHEDULER_CHECK_MS) return;
  lastCheckMs = millis();

  if (!timeSynced()) return;
  evaluateSchedules();
}

void setSchedules(const Schedule* incoming, int count) {
  if (count < 0) count = 0;
  if (count > MAX_SCHEDULES) count = MAX_SCHEDULES;
  for (int i = 0; i < count; i++) {
    // Si cambia el id en esta posición, se reinicia el control de idempotencia.
    if (schedules[i].id != incoming[i].id) {
      lastFiredKey[i] = "";
    }
    schedules[i] = incoming[i];
  }
  // Limpiar claves de posiciones que ya no se usan.
  for (int i = count; i < MAX_SCHEDULES; i++) {
    lastFiredKey[i] = "";
  }
  scheduleCount_ = count;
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
