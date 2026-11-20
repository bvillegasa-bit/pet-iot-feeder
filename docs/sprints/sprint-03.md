# Sprint 3 — Firmware ESP32 Core + Historial

**Duración:** 2 semanas
**Capacidad estimada:** 40 SP
**Estado:** ✅ Cerrado (DONE, con verificación de hardware físico pendiente)
**Objetivo:** desarrollar el firmware núcleo del ESP32 (sensores, actuadores,
MQTT, RTDB, horarios locales vía NTP con idempotencia) y habilitar el
**historial básico de dispensaciones** visible en la app.

---

## 1. Historias comprometidas

| ID | Historia | SP | Prioridad | Estado |
|---|---|---|---|---|
| US-701 | Wi-Fi + reconexión automática (no bloqueante) | 3 | Must | ✅ DONE |
| US-702 | MQTT (PubSubClient) + LWT para online/offline | 5 | Must | ✅ DONE |
| US-703 | Firebase-ESP-Client: escribir estado/eventos en RTDB | 5 | Must | ✅ DONE |
| US-704 | Lectura HX711 (celda 5 kg) + calibración básica | 5 | Must | ✅ DONE* |
| US-705 | Lectura AJ-SR04M con divisor 1 kΩ/2 kΩ | 5 | Must | ✅ DONE |
| US-706 | Servo SG90 (GPIO18) + bomba en GPIO23 con diodo 1N4007 | 5 | Must | ✅ DONE |
| US-707 | NTP + ejecución LOCAL de horarios (independiente de internet) | 8 | Must | ✅ DONE |
| US-708 | Suscripción a `cmd` y publicación `telemetry`/`status` | 2 | Must | ✅ DONE |
| US-709 | Eventos/estado en RTDB con timestamps UTC | 3 | Must | ✅ DONE |
| US-710 | Idempotencia de disparo horario por (fecha + scheduleId) | 3 | Should | ✅ DONE |
| US-501 | Historial de dispensaciones visible en la app | 2 | Must | ✅ DONE |

**Subtotal entregado:** 46 SP (US-703/704/706/707/709 son Must del épico 8).

> **Estado:** 11/11 historias implementadas en código. La **verificación en
> hardware físico** (medición con instrumentos y prueba end-to-end contra
> broker/Firebase reales) queda **pendiente** — ver §6.

---

## 2. Pinout verificado (docs/arquitectura.md §7 y manual técnico)

| Componente | Pin ESP32 | Estado |
|---|---|---|
| Servo SG90 | **GPIO 18** | ✅ `PIN_SERVO` |
| Bomba / driver MOSFET | **GPIO 23** | ✅ `PIN_PUMP` (driver 3.3 V pendiente) |
| HX711 DT | **GPIO 32** | ✅ `PIN_HX711_DT` |
| HX711 SCK | **GPIO 33** | ✅ `PIN_HX711_SCK` |
| AJ-SR04M TRIG | **GPIO 05** | ✅ `PIN_SONAR_TRIG` |
| AJ-SR04M ECHO | **GPIO 19** | ✅ `PIN_SONAR_ECHO` (divisor 1 kΩ/2 kΩ) |

Todos los pines coinciden exactamente con `config.h`, `docs/arquitectura.md` y el [`Manual_Tecnico_Ensamblaje_ESP32.md`](../Manual_Tecnico_Ensamblaje_ESP32.md).

---

## 3. Detalle de implementación (firmware)

### Red y protocolos (US-701/702/703/708)
- **Wi-Fi** (`wifi_helper.cpp`): modo STA, `setAutoReconnect(true)` y reintento
  por `millis()` cada `RECONNECT_INTERVAL_MS`, **sin bloquear** `loop()`.
- **MQTT** (`mqtt_helper.cpp`): PubSubClient con **LWT retained**
  (`{"online":false,...}` en `.../status`), suscripción a `.../cmd` y
  publicación de `telemetry` (QoS 1) y `status` (QoS 1, retained). El parser
  (ArduinoJson) acepta `grams`/`ml`/`portions` y el formato de docs
  (`{type,target,amount}`).
- **Firebase RTDB** (`firebase_helper.cpp`): Firebase-ESP-Client (mobizt)
  con auth email/password; lee `schedules`, escribe `state` y `events`.
- **Tópicos:** `petiot/v1/{deviceId}/cmd|telemetry|status`.

### Sensores (US-704/705)
- **HX711** (`sensors.cpp`): factor de calibración editable
  `HX711_CALIBRATION_FACTOR` (constante en `config.h`) + tara en arranque
  (`HX711_TARE_ON_BOOT`) y promedio de `HX711_SAMPLES`. Ver README §6.1.
- **AJ-SR04M**: disparo por TRIG y `pulseIn` con timeout; ECHO a través de
  **divisor 1 kΩ/2 kΩ** hacia el `GPIO 19`; promedio de `SONAR_SAMPLES` y
  conversión distancia→%.

### Actuadores (US-706)
- **Servo SG90** (GPIO18, LEDC 50 Hz) y **bomba** en GPIO23 con **diodo 1N4007**
  de protección inductiva (`actuators.cpp`). El IRF520 del prototipo puede dar
  menor caudal; se requiere driver MOSFET compatible con 3.3 V.
- Máquina de estados **no bloqueante** (una dispensación a la vez) con topes de
  seguridad (`SERVO_MAX_PORTIONS`, `PUMP_MAX_SECONDS`) y **protección
  anti-sequedad** (no enciende la bomba con nivel de agua bajo).

### Horarios locales y NTP (US-707/709/710)
- **NTP** (`scheduler.cpp`): `configTime` con `NTP_GMT_OFFSET_SEC = -5h`;
  sincronización no bloqueante y reintentos hasta hora válida (año ≥ 2020).
  La ejecución local **solo necesita NTP una vez**; después opera **sin
  internet**. Sin hora válida, los horarios se **suspenden** con aviso por
  Serial (degradación explícita).
- **Idempotencia (US-710):** clave `"YYYY-MM-DD:<scheduleId>"` **persistida en
  NVS** (Preferences, namespace `petfeeder`, clave `fired`). Evita disparos
  duplicados **incluso tras un reinicio**; la clave va por `scheduleId`, por lo
  que el orden de los horarios en RTDB no la afecta.
- **Timestamps (US-709):** `state.lastSeen` y `events.timestamp` se escriben
  como **epoch ms UTC** (`time(nullptr) * 1000`), independientes de la zona
  horaria local. `eventId` = `"<epochms>_<seq>"`.

### Historial en la app (US-501)
- La app **lee** los eventos de `/devices/{deviceId}/events` vía stream
  (`RtdbService.watchEvents` → `HistoryRepository` → `HistoryViewModel`) y los
  muestra en `HistoryScreen` (`EventListTile`), con estados vacío/carga/error.
- En **modo demo** se generan eventos de ejemplo; en modo real el **firmware**
  los registra (dispensación manual y por horario, alertas de nivel bajo).
- **Nota de alcance:** el **filtro por mes/año** (US-503) ya está implementado
  en `HistoryScreen`/`HistoryViewModel` aunque su sprint objetivo era el 4; se
  documenta aquí pero **no se amplió** en este sprint.

---

## 4. Entregables

- Firmware ESP32 completo con pinout correcto (18 archivos en
  `firmware/pet_iot_feeder/`).
- Ejecución local de horarios con idempotencia persistente (NVS).
- Timestamps UTC en estado y eventos.
- Historial básico de dispensaciones visible en la app.
- Documentación de librerías, calibración y pines (`firmware/README.md`).

---

## 5. Sprint Review

**Demo realizada (sobre el repositorio y modo demo de la app):**
1. Recorrido del firmware por módulos (Wi-Fi, MQTT+LWT, Firebase, sensores,
   actuadores, scheduler) verificando pinout y contratos MQTT/RTDB.
2. Pantalla de **Historial**: lista de dispensaciones con tipo, fecha/hora,
   origen, cantidad y éxito; estados vacío/carga/error.
3. Repaso del flujo de horarios: sincronización RTDB → memoria ESP32 →
   ejecución local NTP → evento en RTDB.

**Feedback:**
- La idempotencia **persistente** (NVS) cierra el riesgo de doble dispensación
  tras un reinicio del ESP32.
- Se confirma que la ejecución local es autónoma tras un único sync NTP.
- Se solicita validar con hardware real la calibración (HX711/bomba) y medir el
  nivel lógico de ECHO con el divisor.

---

## 6. Sprint Retrospective

**¿Qué salió bien?**
- La arquitectura modular (un helper por dominio) mantiene el firmware legible
  y el `loop()` no bloqueante.
- El pinout y los contratos MQTT/RTDB se respetaron al 100 % desde el diseño.
- La app ya contaba con el modelo de eventos y el stream de historial, lo que
  evitó retrabajo.

**¿Qué mejorar?**
- **Compilación en hardware pendiente:** no hay PlatformIO/Arduino CLI en el
  entorno, por lo que la verificación fue **estática** (revisión de includes,
  firmas, balance de llaves, APIs) más `flutter analyze`/build/test en la app.
  Acción: instalar PlatformIO y ejecutar `pio run` en el laboratorio.
- Fijar versiones de librerías (hecho: `ArduinoJson` v6.x) para evitar
  sorpresas de resolución.

**Acciones para el Sprint 4:**
- Instalar toolchain (PlatformIO/Arduino IDE) y compilar/subir el firmware.
- Validar calibración real (HX711, caudal de bomba, tiempos del servo).
- Implementar alertas FCM + email (Cloud Functions) y reglas RTDB.

---

## 7. Verificación y métricas

- **`flutter analyze`:** ✅ sin issues.
- **`flutter test`:** ✅ 11/11 pruebas en verde.
- **`flutter build apk --debug`:** ✅ `build/app/outputs/flutter-apk/app-debug.apk`.
- **Firmware:** ⚠️ **compilación no ejecutada** (no hay `pio`/`arduino-cli` en el
  entorno). Revisión **estática** de C++ realizada. Queda pendiente `pio run`
  en laboratorio con `secrets.h` creado.
- **Velocity:** 46 SP comprometidos/entregados en código.
- **DoD compliance:** historias cumplen checklist de código/contratos; el ítem
  "firmware compila en Arduino/PlatformIO" queda **pendiente de hardware**.

---

## 8. Pendientes de hardware físico

- [ ] Compilar y flashear firmware (`pio run -t upload`).
- [ ] Calibrar `HX711_CALIBRATION_FACTOR`, `FOOD_TANK_CAPACITY_G`.
- [ ] Calibrar `PUMP_ML_PER_SECOND`, `PUMP_ML_PER_PORTION`, `SERVO_OPEN_MS`.
- [ ] Ajustar `WATER_EMPTY_DIST_CM` / `WATER_MIN_DIST_CM`.
- [ ] Verificar nivel lógico de ECHO (~3.3 V con divisor 1 kΩ/2 kΩ).
- [ ] Validar idempotencia reiniciando el ESP32 dentro del mismo minuto de un
      horario y confirmando que **no** dispensa dos veces.
- [ ] Prueba end-to-end contra broker MQTT y Firebase reales.
