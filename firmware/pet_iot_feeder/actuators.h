#pragma once

// ============================================================================
//  actuators.h - Control de actuadores (servo de comida y bomba de agua)
// ----------------------------------------------------------------------------
//  Diseño NO bloqueante: las dispensaciones se ejecutan como una máquina de
//  estados que avanza desde loop(), usando millis() en lugar de delay().
//  Una dispensación a la vez (el recurso físico es compartido por la lógica).
// ============================================================================

#include <Arduino.h>

namespace Actuators {

// Inicializa servo (LEDC 50 Hz) y pin del MOSFET, dejando todo apagado.
void begin();

// Avanza la máquina de estados de dispensación. Llamar en cada loop().
void loop();

// Solicita dispensar comida (n porciones). Devuelve false si ya está ocupado
// o si los parámetros son inválidos.
bool dispenseFood(int portions);

// Solicita dispensar agua (n porciones -> segundos según caudal calibrado).
// Devuelve false si ya está ocupado, hay protección anti-sequedad, o inválido.
bool dispenseWater(int portions);

// true mientras hay una dispensación en curso.
bool isBusy();

// Estado legible para telemetría: "idle" | "dispensing".
const char* stateString();

}  // namespace Actuators
