#pragma once

// ============================================================================
//  scheduler.h - Ejecución LOCAL de horarios con hora NTP (ADR-003)
// ----------------------------------------------------------------------------
//  - Sincroniza la hora vía NTP (configTime) para operar offline.
//  - Mantiene en memoria los horarios sincronizados desde RTDB.
//  - Revisa periódicamente si la hora/día local coincide con algún horario y
//    dispara un callback (la .ino se encarga de actuar + registrar el evento).
//  - Idempotencia (US-710): clave "YYYY-MM-DD:<scheduleId>" persistida en NVS
//    (Preferences); nunca dispara dos veces el mismo horario el mismo día,
//    ni siquiera tras un reinicio del ESP32.
//  - Solo requiere NTP una vez al arrancar; después opera sin internet. Si no
//    hay hora sincronizada, suspende la ejecución y avisa por Serial.
// ============================================================================

#include <Arduino.h>

// Representación en memoria de un horario (subconjunto del nodo RTDB).
//
// El firmware acepta DOS formatos de origen, ambos mapeados a esta estructura:
//   A) Formato app/docs (primario): {time:"HH:MM", target, days:[1..7],
//      foodAmount_g, waterAmount_ml, enabled}
//   B) Formato alterno: {hour, minute, portions, target, days, enabled}
// days: 1=Lunes ... 7=Domingo (convención de la app Flutter).
struct Schedule {
  String id;
  int    hour;
  int    minute;
  String target;        // "food" | "water" | "both"
  int    portionsFood;  // porciones de comida derivadas
  int    portionsWater; // porciones de agua derivadas
  float  amountG;       // gramos de comida
  float  amountMl;      // mililitros de agua
  bool   enabled;
  bool   days[8];       // índice 1..7 (se ignora el 0)
};

namespace Scheduler {

// Callback invocado cuando un horario debe ejecutarse.
using DispatchFn = void (*)(const Schedule& sched);

// Inicia/configura NTP. No bloquea (la sincronización se completa en loop()).
void begin();

// Avanza la lógica temporal. Llamar en cada loop().
void loop();

// Fuerza la (re)sincronización NTP.
void syncTime();

// true si ya se obtuvo una hora válida (año >= 2020).
bool timeSynced();

// Reemplaza la lista de horarios en memoria (llamado al leer RTDB).
void setSchedules(const Schedule* schedules, int count);

// Cantidad de horarios actualmente en memoria.
int scheduleCount();

// Registra la función a invocar cuando un horario se dispare.
void setDispatchCallback(DispatchFn cb);

// Hora local actual (true si válida).
bool getLocalTime(struct tm& out);

// Marca de tiempo local en milisegundos epoch (UTC), para eventos/RTDB.
uint64_t epochMs();

}  // namespace Scheduler
