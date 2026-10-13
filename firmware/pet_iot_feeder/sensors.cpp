// ============================================================================
//  sensors.cpp - Implementación de HX711 (comida) y JSN-SR04T (agua)
// ============================================================================

#include "sensors.h"

#include <HX711.h>

#include "config.h"

namespace Sensors {

namespace {

HX711 scale;

// Últimos valores válidos (estado interno).
float foodWeight = 0.0f;
float foodPct = 0.0f;
float waterDist = SONAR_INVALID_CM;
float waterPct = 0.0f;
bool foodOk = false;
bool waterOk = false;

// --- Calibración / lectura del ultrasónico --------------------------------
// Envía un pulso de disparo y mide el ancho del eco.
// Devuelve la distancia en cm o SONAR_INVALID_CM si hay timeout.
float readDistanceOnce() {
  digitalWrite(PIN_SONAR_TRIG, LOW);
  delayMicroseconds(2);
  digitalWrite(PIN_SONAR_TRIG, HIGH);
  delayMicroseconds(10);
  digitalWrite(PIN_SONAR_TRIG, LOW);

  // pulseIn con timeout: no se queda colgado si no hay eco.
  unsigned long duration = pulseIn(PIN_SONAR_ECHO, HIGH, SONAR_TIMEOUT_US);
  if (duration == 0) return SONAR_INVALID_CM;

  // Velocidad del sonido ~343 m/s -> 58 us por cm (ida y vuelta).
  return (float)duration / 58.0f;
}

// Promedia varias lecturas del ultrasónico descartando las inválidas.
float readDistanceAvg() {
  float sum = 0.0f;
  int valid = 0;
  for (int i = 0; i < SONAR_SAMPLES; i++) {
    float d = readDistanceOnce();
    if (d != SONAR_INVALID_CM) {
      sum += d;
      valid++;
    }
    delay(30);  // 30 ms entre disparos (evita ecos cruzados); acotado y breve.
  }
  if (valid == 0) return SONAR_INVALID_CM;
  return sum / (float)valid;
}

// Convierte distancia (cm) en % de agua. 0% = depósito vacío (fondo),
// 100% = agua cerca del sensor.
float distanceToWaterPct(float distCm) {
  if (distCm == SONAR_INVALID_CM) return waterPct;  // conserva último válido
  const float span = WATER_EMPTY_DIST_CM - WATER_MIN_DIST_CM;
  if (span <= 0.0f) return 0.0f;
  float pct = (WATER_EMPTY_DIST_CM - distCm) / span * 100.0f;
  if (pct < 0.0f) pct = 0.0f;
  if (pct > 100.0f) pct = 100.0f;
  return pct;
}

}  // namespace

void begin() {
  // Ultrasónico
  pinMode(PIN_SONAR_TRIG, OUTPUT);
  pinMode(PIN_SONAR_ECHO, INPUT);
  digitalWrite(PIN_SONAR_TRIG, LOW);

  // Celda de carga / HX711
  scale.begin(PIN_HX711_DT, PIN_HX711_SCK);
  scale.set_scale(HX711_CALIBRATION_FACTOR);

  if (!scale.is_ready()) {
    Serial.println("[Sensores] AVISO: HX711 no responde (revisar cableado).");
    foodOk = false;
  } else if (HX711_TARE_ON_BOOT) {
    // Tara: se asume el depósito en su peso base al arrancar.
    Serial.println("[Sensores] Tarando celda de carga... (depósito debe estar en reposo)");
    scale.tare();
  }

  Serial.println("[Sensores] Inicializados (HX711 + JSN-SR04T).");
}

void read() {
  // --------- Nivel de comida (HX711) ---------
  foodOk = scale.is_ready();
  if (foodOk) {
    // get_units() promedia internamente N lecturas y aplica el factor de escala.
    foodWeight = scale.get_units(HX711_SAMPLES);
    if (foodWeight < 0.0f) foodWeight = 0.0f;  // tolerar pequeños negativos por tara
    foodPct = (foodWeight / FOOD_TANK_CAPACITY_G) * 100.0f;
    if (foodPct > 100.0f) foodPct = 100.0f;
  }

  // --------- Nivel de agua (JSN-SR04T) ---------
  float d = readDistanceAvg();
  if (d != SONAR_INVALID_CM) {
    waterDist = d;
    waterPct = distanceToWaterPct(d);
    waterOk = true;
  } else {
    waterOk = false;
    Serial.println("[Sensores] AVISO: lectura ultrasónica inválida (timeout).");
  }
}

float foodWeightG()     { return foodWeight; }
float foodLevelPct()    { return foodPct; }
float waterDistanceCm() { return waterDist; }
float waterLevelPct()   { return waterPct; }
bool  foodSensorOk()    { return foodOk; }
bool  waterSensorOk()   { return waterOk; }

}  // namespace Sensors
