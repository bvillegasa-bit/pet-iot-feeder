# PET-IoT Feeder - Firmware ESP32

Firmware del dispositivo dispensador de comida y agua para mascotas. El ESP32:

- Ejecuta los **horarios localmente** (sincroniza hora por NTP) para funcionar sin internet.
- Se comunica con la app Flutter por **MQTT** (comandos y telemetría) y **Firebase RTDB** (estado, horarios e historial).
- Lee el nivel de **comida** (celda de carga 5 kg + HX711) y de **agua** (ultrasónico AJ-SR04M).
- Actúa sobre un **servo SG90** (comida) y una **bomba 5 V** (agua). El `GPIO 23` está reservado para un driver MOSFET compatible con 3.3 V; el IRF520 del manual es solo la referencia del prototipo y puede dar menor caudal.

Los contratos (tópicos MQTT, esquema RTDB, pinout) respetan `docs/arquitectura.md`. El cableado físico detallado está en [`docs/Manual_Tecnico_Ensamblaje_ESP32.md`](../docs/Manual_Tecnico_Ensamblaje_ESP32.md) y en [`docs/GUIA_CONEXION_DISPOSITIVOS_IOT.md`](../docs/GUIA_CONEXION_DISPOSITIVOS_IOT.md).

---

## 1. Hardware requerido

| Cantidad | Componente |
|---|---|
| 1 | ESP32 DOIT DevKit V1 (30 pines) |
| 1 | Micro servo SG90 (azul) |
| 1 | Celda de carga 5 kg + módulo HX711 |
| 1 | Sensor ultrasónico impermeable AJ-SR04M |
| 1 | Bomba sumergible DC + manguera |
| 1 | Módulo MOSFET IRF520 (referencia del manual; ver aviso) |
| 1 | Diodo 1N4007 (protección inductiva de la bomba) |
| 1 | Resistencias 1 kΩ y 2 kΩ (divisor para ECHO) |
| 1 | Fuente 5 V DC + DC Jack + interruptor basculante de 2 terminales |
| 1 | Protoboard de 830 puntos y cables jumper Dupont |

> **Alimentación:** el servo SG90 y la bomba se alimentan desde la **fuente 5 V externa** (no desde el ESP32). Unificar **GND común** entre ESP32, fuente 5 V, MOSFET, HX711 y AJ-SR04M. El `VIN` del ESP32 queda sin conectar mientras se programa por USB.

---

## 2. Cableado (pin ESP32 ↔ componente)

| Componente | Pin del componente | Pin ESP32 | Notas |
|---|---|---|---|
| Servo SG90 | Señal (naranja) | **GPIO 18** | PWM 50 Hz. Rojo a 5 V externo, marrón a GND. |
| Servo SG90 | VCC / GND | 5 V externo / GND | NO alimentar desde 3.3 V. |
| MOSFET (bomba) | `SIG` | **GPIO 23** | Requiere driver MOSFET con lógica 3.3 V. Diodo 1N4007 en paralelo con la bomba. |
| HX711 | DT (Data) | **GPIO 32** | Entrada digital. |
| HX711 | SCK (Clock) | **GPIO 33** | Salida digital. |
| HX711 | VCC / GND | **3.3 V (`3V3`)** / GND | Nunca alimentar el HX711 desde el riel de 5 V. |
| AJ-SR04M | TRIG | **GPIO 05** | Señal directa de 3.3 V. |
| AJ-SR04M | ECHO | **GPIO 19** | **Divisor 1 kΩ/2 kΩ** para bajar 5 V → 3.3 V. |
| AJ-SR04M | 5V / GND | 5 V externo / GND | GND común. |
| Fuente 5 V | IN | — | Interruptor basculante en la línea. |
| GND común | GND | GND | Unificar todas las tierras. |

> **Importante (ECHO):** el AJ-SR04M entrega 5 V en ECHO. El divisor resistivo (1 kΩ entre ECHO y el nodo, 2 kΩ entre el nodo y GND) reduce el nivel a ~3.3 V antes del `GPIO 19`.

> **Importante (IRF520):** el manual advierte que el IRF520 necesita `VGS > 3.3 V` para saturarse; si el caudal es bajo, reemplazar el módulo por uno compatible con 3.3 V. **Nunca aplicar 5 V al `GPIO 23`.**

---

## 2.1 Diagrama de cableado (ASCII)

```
   5V DC ──[Interruptor]──┬─────────────── VCC Servo SG90 (rojo)
                          ├─────────────── 5V del AJ-SR04M
                          ├─────────────── VCC / VIN del MOSFET
                          └──[ Salida MOSFET ]── bomba + / - (con 1N4007 en paralelo)

   ESP32 3V3 ─────────────► VCC HX711 (exclusivo)
   ESP32 GPIO18 ──────────► Señal Servo SG90
   ESP32 GPIO32 ──────────► HX711 DT
   ESP32 GPIO33 ──────────► HX711 SCK
   ESP32 GPIO05 ──────────> AJ-SR04M TRIG
   ESP32 GPIO19 ──────────  AJ-SR04M ECHO (a través de divisor 1k/2k)
   ESP32 GPIO23 ──────────► SIG del driver MOSFET (bomba)
   GND (ESP32) ──────────── GND común (5 V, MOSFET, HX711, AJ-SR04M)
```

---

## 2.2 Estructura del proyecto

```
firmware/
  README.md
  platformio.ini
  pet_iot_feeder/
    pet_iot_feeder.ino      # setup()/loop() orquestador
    config.h                # pinout, constantes, tópicos, umbrales
    secrets.example.h       # plantilla de credenciales (copiar a secrets.h)
    wifi_helper.h/.cpp      # WiFi con reconexión no bloqueante
    mqtt_helper.h/.cpp      # PubSubClient: LWT, subscribe cmd, publica estado/telemetría
    firebase_helper.h/.cpp  # Firebase RTDB: leer horarios, escribir estado/eventos
    sensors.h/.cpp          # HX711 (comida) y AJ-SR04M (agua)
    actuators.h/.cpp        # servo (comida) y bomba (agua)
    scheduler.h/.cpp        # horarios locales con NTP
```

---

## 3. Librerías

| Librería | Autor | Uso |
|---|---|---|
| PubSubClient | knolleary | Cliente MQTT |
| Firebase ESP Client | mobizt | Firebase RTDB por HTTPS |
| HX711 | bogde | Celda de carga |
| ESP32Servo | madhephaestus | Servo con LEDC |
| ArduinoJson | bblanchon | Parseo/serialización JSON |
| Preferences | ESP32 core (incluida) | Persistencia NVS de la idempotencia de horarios |
| time / configTime | ESP32 core (incluida) | Sincronización NTP para horarios locales |

> **Versiones:** `platformio.ini` fija **ArduinoJson `^6.21.5`** porque el firmware
> usa la API v6 (`StaticJsonDocument`, `serialized`), eliminada en ArduinoJson 7.x.

Con PlatformIO se instalan automáticamente desde `platformio.ini`.

---

## 4. Compilación

### 4.1 PlatformIO (recomendado)

Desde la carpeta `firmware/`:

```bash
pio run                 # compilar
pio run --target upload # subir al ESP32
pio device monitor      # monitor serie (115200)
```

> `platformio.ini` define `src_dir = pet_iot_feeder`, por lo que el código del subdirectorio se compila directamente.

### 4.2 Arduino IDE

1. Instalar el gestor de tarjetas **esp32 by Espressif Systems** (Archivo → Preferencias → URLs adicionales:
   `https://raw.githubusercontent.com/espressif/arduino-esp32/gh-pages/package_esp32_index.json`).
2. Instalar las 5 librerías del punto 3 desde el Gestor de Librerías.
3. Abrir `firmware/pet_iot_feeder/pet_iot_feeder.ino` (el IDE carga los `.h/.cpp` del mismo directorio).
4. Seleccionar placa **ESP32 Dev Module** y el puerto correcto.

---

## 5. Configuración

1. Copiar la plantilla de secretos:

   ```powershell
   Copy-Item firmware\pet_iot_feeder\secrets.example.h firmware\pet_iot_feeder\secrets.h
   ```
   ```bash
   cp firmware/pet_iot_feeder/secrets.example.h firmware/pet_iot_feeder/secrets.h
   ```

2. Rellenar `secrets.h` con:
   - `WIFI_SSID` / `WIFI_PASSWORD` (red **2.4 GHz**; el ESP32 no conecta a 5 GHz)
   - `MQTT_HOST`, `MQTT_PORT`, `MQTT_USER`, `MQTT_PASSWORD`
     (deben coincidir con la app: por defecto `broker.emqx.io:1883`, sin credenciales)
   - `FIREBASE_API_KEY`, `FIREBASE_DATABASE_URL`, `FIREBASE_USER_EMAIL`, `FIREBASE_USER_PASSWORD`

   > `secrets.h` está en `.gitignore`: **nunca** se sube al repositorio.

3. Ajustar `config.h`:
   - `DEVICE_ID` es la fuente única de verdad y debe coincidir con el deviceId
     registrado en la app (por defecto `pet-feeder-01`).
   - Constantes de calibración (ver punto 6).

---

## 6. Calibración

> El manual técnico no especifica valores numéricos para el factor del HX711, los ángulos/tiempos del servo ni el caudal de la bomba. Los valores de `config.h` son puntos de partida; ajustarlos con el hardware real.

### 6.1 Celda de carga (nivel de comida)

1. Con el depósito en su peso base y vacío, el firmware tara automáticamente al arrancar (`HX711_TARE_ON_BOOT`).
2. Para calibrar el **factor de escala**:
   1. Coloca un peso conocido (ej. 1000 g) sobre la celda.
   2. Ajusta `HX711_CALIBRATION_FACTOR` en `config.h` hasta que el monitor serie muestre el peso correcto.
   3. Referencia: `factor = lectura_cruda / peso_conocido` (el firmware usa `get_units()`).
3. Ajusta `FOOD_TANK_CAPACITY_G` (por defecto 5000 g) según tu depósito real.

### 6.2 Sensor ultrasónico (nivel de agua)

1. Fija la sonda **fuera del agua**, en forma vertical y sin inclinación hacia las paredes; respeta la zona muerta. El manual reporta lecturas estables alrededor de **20 cm**.
2. Mide la distancia del sensor a la **superficie del agua con el depósito lleno** → ajusta `WATER_MIN_DIST_CM`.
3. Mide la distancia con el **depósito vacío** → ajusta `WATER_EMPTY_DIST_CM` (por defecto 20 cm = 200 mm).
4. Verifica con el monitor serie que `waterLevel` va de 0 % (vacío) a 100 % (lleno).

### 6.3 Actuadores

- **Servo:** ajusta `SERVO_ANGLE_CLOSED`, `SERVO_ANGLE_OPEN` y `SERVO_OPEN_MS` hasta que cada porción deje caer la cantidad deseada.
- **Bomba:** mide cuántos ml entrega en 1 segundo y ajusta `PUMP_ML_PER_SECOND` (por defecto 30 ml/s). `PUMP_ML_PER_PORTION` (50 ml) define el tamaño de una "porción" de agua.

### 6.4 Horarios locales: NTP, idempotencia y modo offline

- **NTP:** al arrancar, `Scheduler::begin()` configura `configTime` (zonas
  `NTP_GMT_OFFSET_SEC = -5h`). La sincronización es **no bloqueante** y se
  reintenta cada `RECONNECT_INTERVAL_MS` hasta obtener una hora válida
  (año ≥ 2020).
- **Ejecución local:** una vez sincronizada la hora, los horarios se evalúan
  contra el **RTC interno** cada `SCHEDULER_CHECK_MS` (30 s). **No se requiere
  internet ni broker** en ese momento: si Wi-Fi/MQTT/Firebase caen, los horarios
  siguen disparándose localmente (ADR-003).
- **Sin NTP (degradado):** si nunca se obtuvo hora válida, los horarios quedan
  **suspendidos** y se imprime por Serial
  `[Scheduler] Horarios suspendidos: hora NTP no sincronizada.`
- **Idempotencia (US-710):** cada disparo se registra con la clave
  `"YYYY-MM-DD:<scheduleId>"` en **NVS (Preferences**, namespace `petfeeder`,
  clave `fired`)**. Esto evita duplicados **incluso tras un reinicio** dentro
  del mismo día. La clave va por `scheduleId`, por lo que el orden de los
  horarios en RTDB no afecta la idempotencia.

---

## 7. Contratos de comunicación

### 7.1 Tópicos MQTT

| Tópico | Dirección | QoS | Retained |
|---|---|---|---|
| `petiot/v1/{deviceId}/cmd` | App → ESP32 | 1 | No |
| `petiot/v1/{deviceId}/telemetry` | ESP32 → App | 1 | No |
| `petiot/v1/{deviceId}/status` | ESP32 → App | 1 | Sí (+ LWT) |

- **LWT:** si el ESP32 se desconecta abruptamente, el broker publica `{"online":false,...}` en `.../status`.
- **Comando:** `{"action":"dispense_food","portions":1}` o `{"action":"dispense_water","portions":2}`.
- **Telemetría:** `{"ts":...,"foodLevel":78,"waterLevel":65,"foodWeight_g":245,"waterDist_cm":12,"status":"idle"}` (valores de `status`: `idle` | `dispensing` | `low` | `error`).

### 7.2 Firebase RTDB

```
/devices/{deviceId}/state      -> foodLevel, waterLevel, foodWeight_g, waterDist_cm, status, online, lastSeen
/devices/{deviceId}/schedules  -> {scheduleId}: enabled, time, target, foodAmount_g, waterAmount_ml, days[], createdAt, updatedAt
/devices/{deviceId}/events     -> {eventId}: type, origin, timestamp, amount_g, amount_ml, detail, success
```

> El parser de horarios acepta tanto el contrato de la app (`time`, `foodAmount_g`, `waterAmount_ml`, `target`, `days`) como un esquema alterno (`hour`, `minute`, `portions`).
>
> **Timestamps:** `state.lastSeen` y `events.timestamp` se escriben como
> **epoch en milisegundos UTC** (`time(nullptr) * 1000`), independientes de la
> zona horaria local (UTC-5 solo afecta la ejecución de horarios, no las marcas
> de tiempo).

---

## 8. Prueba con MQTT Explorer

1. Instala **MQTT Explorer** (http://mqtt-explorer.com/) y conéctalo al mismo broker (`MQTT_HOST`/`MQTT_PORT`/credenciales).
2. Configura `Host`, `Port`, usuario y contraseña del broker. Recuerda activar **Advanced → Topics** para ver todos.
3. Verifica que aparezca `petiot/v1/{DEVICE_ID}/status` con:
   ```json
   {"online":true,"fw":"v1.0.0","ip":"192.168.x.x","rssi":-60,"status":"idle","ts":...}
   ```
4. Observa la telemetría en `petiot/v1/{DEVICE_ID}/telemetry` (cada 5 s).
5. Para probar un comando, publica manualmente en `petiot/v1/{DEVICE_ID}/cmd`:
   ```json
   {"action":"dispense_food","portions":1}
   ```
   El servo debe abrir/cerrar y luego publicar telemetría/estado actualizado.

---

## 9. Solución de problemas

| Síntoma | Posible causa / solución |
|---|---|
| No conecta a WiFi | SSID/contraseña 2.4 GHz; verificar `secrets.h`. |
| `rc=-2` en MQTT | Broker inalcanzable o credenciales inválidas. |
| `rc=-4` en MQTT | Usuario/contraseña MQTT incorrectos. |
| HX711 no responde | Revisar DT/SCK (GPIO 32/33) y que `VCC` esté en `3V3`, no en 5 V. |
| Lectura ultrasónica inválida | Verificar divisor en ECHO y GND común. |
| Horarios no disparan | Verificar hora NTP (año ≥ 2020) en el monitor serie y `days[]`/`enabled`. |
| Firebase "no listo" | Revisar `FIREBASE_*` en `secrets.h` y reglas RTDB. |
