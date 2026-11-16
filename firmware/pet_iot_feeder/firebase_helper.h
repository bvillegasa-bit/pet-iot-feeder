#pragma once

// ============================================================================
//  firebase_helper.h - Wrapper de Firebase RTDB (Firebase-ESP-Client / mobizt)
// ----------------------------------------------------------------------------
//  Rutas gestionadas (docs/arquitectura.md §6.1):
//    /devices/{deviceId}/state      -> writeState()
//    /devices/{deviceId}/schedules  -> readSchedules()
//    /devices/{deviceId}/events     -> logEvent()
//  Comunicación por HTTPS con autenticación email/password (usuario de servicio).
// ============================================================================

#include <Arduino.h>

#include "scheduler.h"  // struct Schedule

namespace FirebaseHelper {

// Inicializa la configuración y el cliente Firebase.
// Bloquea durante el handshake TLS (BearSSL): ejecutar desde una tarea
// dedicada con pila amplia, NO desde loopTask (ver pet_iot_feeder.ino).
void begin();

// Tareas periódicas del cliente Firebase. Llamar en cada loop().
void loop();

// true cuando el SDK está listo (token obtenido y conexión HTTPS disponible).
bool isReady();

// Lee y parsea los horarios de /devices/{deviceId}/schedules.
// Devuelve la cantidad de horarios válidos escritos en 'out'.
// Soporta el contrato de la app (time/foodAmount_g/waterAmount_ml/target/days)
// y un esquema alterno (hour/minute/portions).
int readSchedules(Schedule* out, int maxCount);

// Escribe el estado del dispositivo en /devices/{deviceId}/state.
bool writeState(float foodLevelPct,
                float waterLevelPct,
                float foodWeightG,
                float waterDistCm,
                const char* status,
                bool online);

// Registra un evento en /devices/{deviceId}/events/{eventId}.
// 'type'   -> dispense_food|dispense_water|manual_dispense|low_food|low_water|error|state_change
// 'origin' -> local_schedule|manual_app|manual_button|system
bool logEvent(const char* type,
              float amountG,
              float amountMl,
              const char* origin,
              const char* detail,
              bool success);

// Lee /devices/{deviceId}/info/ownerUid (para validaciones/reportes).
bool readOwnerUid(String& out);

}  // namespace FirebaseHelper
