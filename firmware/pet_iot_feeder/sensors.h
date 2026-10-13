#pragma once

// ============================================================================
//  sensors.h - Lectura de sensores (nivel de comida y de agua)
// ----------------------------------------------------------------------------
//  - Celda de carga 5 kg + HX711  -> peso (g) -> % de comida.
//  - JSN-SR04T V3.0 (ultrasónico) -> distancia (cm) -> % de agua.
//  Ambas lecturas se promedian para reducir ruido.
// ============================================================================

#include <Arduino.h>

namespace Sensors {

// Inicializa HX711 (y tara si HX711_TARE_ON_BOOT) y los pines del ultrasónico.
void begin();

// Realiza una lectura completa de ambos sensores y actualiza el estado interno.
// No usar delay() largos; la lectura del HX711 es breve y acotada.
void read();

// --- Accesores al último valor leído --------------------------------------
float foodWeightG();      // peso actual del depósito de comida (g)
float foodLevelPct();     // nivel de comida 0..100 (%)
float waterDistanceCm();  // distancia medida por el ultrasónico (cm)
float waterLevelPct();    // nivel de agua 0..100 (%)
bool  foodSensorOk();     // true si el HX711 respondió en la última lectura
bool  waterSensorOk();    // true si el ultrasónico dio una lectura válida

}  // namespace Sensors
