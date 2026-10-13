// ============================================================================
//  actuators.cpp - Máquina de estados de dispensación (servo + bomba)
// ============================================================================

#include "actuators.h"

#include <ESP32Servo.h>

#include "config.h"
#include "sensors.h"

namespace Actuators {

namespace {

Servo servo;

// --- Modos de la máquina de estados ---
enum Mode { MODE_NONE, MODE_FOOD, MODE_WATER };

// --- Fases internas para la dispensación de comida ---
enum FoodPhase { FOOD_OPEN, FOOD_CLOSE };

Mode mode = MODE_NONE;

// Progreso de comida
FoodPhase foodPhase = FOOD_OPEN;
int foodPortionsLeft = 0;
int foodPortionsTotal = 0;
unsigned long phaseStartMs = 0;

// Progreso de agua
int waterPortionsTotal = 0;
unsigned long pumpStartMs = 0;
unsigned long pumpDurationMs = 0;
bool pumpPrimingDone = false;

// --- Helpers de hardware ---
void servoOpen()  { servo.write(SERVO_ANGLE_OPEN); }
void servoClose() { servo.write(SERVO_ANGLE_CLOSED); }

void pumpOn() {
  digitalWrite(PIN_PUMP, PUMP_ACTIVE_HIGH ? HIGH : LOW);
}

void pumpOff() {
  digitalWrite(PIN_PUMP, PUMP_ACTIVE_HIGH ? LOW : HIGH);
}

// Convierte porciones a duración de encendido de bomba (ms), con topes.
unsigned long portionsToPumpMs(int portions) {
  float ml = (float)portions * PUMP_ML_PER_PORTION;
  float seconds = ml / PUMP_ML_PER_SECOND;
  if (seconds > PUMP_MAX_SECONDS) seconds = PUMP_MAX_SECONDS;
  return (unsigned long)(seconds * 1000.0f);
}

void finishDispense() {
  mode = MODE_NONE;
  pumpOff();
  servoClose();
}

}  // namespace

void begin() {
  // Bomba: apagada por defecto.
  pinMode(PIN_PUMP, OUTPUT);
  pumpOff();

  // Servo: PWM a 50 Hz, con rango de pulso del MG996R.
  servo.setPeriodHertz(SERVO_FREQ_HZ);
  servo.attach(PIN_SERVO, SERVO_MIN_PULSE_US, SERVO_MAX_PULSE_US);
  servoClose();

  Serial.println("[Actuadores] Inicializados (servo cerrado, bomba apagada).");
}

bool dispenseFood(int portions) {
  if (mode != MODE_NONE) {
    Serial.println("[Actuadores] Ocupado: se ignora nueva dispensación.");
    return false;
  }
  if (portions < 1) portions = 1;
  if (portions > SERVO_MAX_PORTIONS) portions = SERVO_MAX_PORTIONS;

  mode = MODE_FOOD;
  foodPhase = FOOD_OPEN;
  foodPortionsLeft = portions;
  foodPortionsTotal = portions;
  phaseStartMs = millis();
  servoOpen();
  Serial.printf("[Actuadores] Dispensando COMIDA: %d porción(es).\n", portions);
  return true;
}

bool dispenseWater(int portions) {
  if (mode != MODE_NONE) {
    Serial.println("[Actuadores] Ocupado: se ignora nueva dispensación.");
    return false;
  }
  if (portions < 1) portions = 1;
  if (portions > PUMP_MAX_PORTIONS) portions = PUMP_MAX_PORTIONS;

  // Protección anti-sequedad: no encender la bomba si el nivel de agua es bajo.
  if (Sensors::waterSensorOk() && Sensors::waterLevelPct() < LOW_LEVEL_PCT) {
    Serial.println("[Actuadores] ABORTADO: nivel de agua bajo (protección anti-sequedad).");
    return false;
  }

  mode = MODE_WATER;
  waterPortionsTotal = portions;
  pumpDurationMs = portionsToPumpMs(portions);
  pumpStartMs = millis();
  pumpPrimingDone = false;
  pumpOn();
  Serial.printf("[Actuadores] Dispensando AGUA: %d porción(es) (~%lu ms).\n",
                portions, pumpDurationMs);
  return true;
}

void loop() {
  if (mode == MODE_NONE) return;

  unsigned long now = millis();

  // ------------------------- COMIDA (servo) -------------------------------
  if (mode == MODE_FOOD) {
    if (foodPhase == FOOD_OPEN) {
      // Compuerta abierta: dejar caer una porción.
      if (now - phaseStartMs >= SERVO_OPEN_MS) {
        servoClose();
        foodPhase = FOOD_CLOSE;
        phaseStartMs = now;
      }
    } else {  // FOOD_CLOSE
      // Compuerta cerrada: asentar y pasar a la siguiente porción.
      if (now - phaseStartMs >= SERVO_SETTLE_MS) {
        foodPortionsLeft--;
        if (foodPortionsLeft > 0) {
          servoOpen();
          foodPhase = FOOD_OPEN;
          phaseStartMs = now;
        } else {
          Serial.printf("[Actuadores] Comida finalizada (%d porción/es).\n",
                        foodPortionsTotal);
          finishDispense();
        }
      }
    }
    return;
  }

  // -------------------------- AGUA (bomba) --------------------------------
  if (mode == MODE_WATER) {
    // Pequeño cebado inicial para arranque suave.
    if (!pumpPrimingDone && now - pumpStartMs >= PUMP_PRIMING_MS) {
      pumpPrimingDone = true;
    }
    if (now - pumpStartMs >= pumpDurationMs) {
      Serial.printf("[Actuadores] Agua finalizada (%d porción/es).\n",
                    waterPortionsTotal);
      finishDispense();
    }
    return;
  }
}

bool isBusy() {
  return mode != MODE_NONE;
}

const char* stateString() {
  return isBusy() ? STATE_DISPENSING : STATE_IDLE;
}

}  // namespace Actuators
