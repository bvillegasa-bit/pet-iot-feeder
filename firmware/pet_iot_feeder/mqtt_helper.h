#pragma once

// ============================================================================
//  mqtt_helper.h - Cliente MQTT (PubSubClient) con LWT y callback de comandos
// ----------------------------------------------------------------------------
//  - Conexión con LWT retained "offline" en .../status (docs §5).
//  - Al conectar: publica "online" (retained) y se suscribe a .../cmd.
//  - publica telemetría periódica en .../telemetry.
//  - El callback parsea el JSON de comando (ArduinoJson) y lo delega.
// ============================================================================

#include <Arduino.h>

namespace MqttHelper {

// Se invoca al recibir un comando válido.
//   action   -> "dispense_food" | "dispense_water"
//   portions -> número de porciones (>= 1)
using CommandFn = void (*)(const String& action, int portions);

// Configura el servidor y registra el callback de comandos.
void begin();

// Gestiona reconexión y recepción de mensajes. Llamar en cada loop().
void loop();

bool isConnected();

void setCommandCallback(CommandFn cb);

// Publica telemetría en .../telemetry (QoS 1). Devuelve true si se envió.
bool publishTelemetry(float foodLevelPct,
                      float waterLevelPct,
                      float foodWeightG,
                      float waterDistCm,
                      const char* status);

// Publica estado en .../status (QoS 1, retained).
bool publishStatus(const char* status);

}  // namespace MqttHelper
