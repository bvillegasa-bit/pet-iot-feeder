# Guía para Conectar los Dispositivos IoT - Pet IoT Feeder

> **Fuente de hardware:** [`Manual_Tecnico_Ensamblaje_ESP32.md`](./Manual_Tecnico_Ensamblaje_ESP32.md), transcripción del manual técnico del prototipo. Esta guía aplica esos valores al firmware del repo.

## 1. Objetivo

Esta guía te ayudará a conectar, configurar y probar el dispensador IoT Pet Feeder con el ESP32, sensores, actuadores y vincularlo con la app Flutter.

## 2. Materiales Necesarios

| Componente | Cantidad | Notas |
|---|---|---|
| ESP32 DOIT DevKit V1 de 30 pines | 1 | Placa principal (USB para programar; `VIN` sin conectar durante la programación) |
| Protoboard de 830 puntos | 1 | Riel derecho rojo = `+5 V`, riel derecho azul = `GND` |
| Fuente regulada externa de 5 V DC + DC Jack hembra | 1 | Con interruptor basculante de 2 terminales en la rama positiva |
| Celda de carga 5 kg + módulo HX711 | 1 | `VCC` del HX711 a `3V3` del ESP32 (nunca a 5 V) |
| Sensor ultrasónico AJ-SR04M | 1 | Placa de 4 pines (`5V`, `TRIG`, `ECHO`, `GND`) + sonda cableada, a prueba de agua |
| Micro servomotor SG90 (azul) | 1 | Rojo = 5 V, marrón = GND, naranja = señal |
| Módulo MOSFET IRF520 (placa roja) | 1 | Referencia del manual; ver aviso sobre caudal/3.3 V más abajo |
| Bomba de agua DC sumergible + manguera | 1 | Solo la bomba y la manguera contactan el agua |
| Diodo 1N4007 | 1 | Protección inductiva en paralelo con la bomba |
| Resistencias 1 kΩ y 2 kΩ | 1 par | Divisor del `ECHO` (5 V → 3.3 V) |
| Cables jumper Dupont | Varios | Macho-macho, hembra-macho y hembra-hembra |

> **Aviso IRF520 (importante):** el manual documenta el módulo IRF520 en `GPIO 23`, pero advierte que su compuerta necesita `VGS > 3.3 V` para saturarse. Por eso el caudal puede ser menor al esperado. **Nunca aplicar 5 V al `GPIO 23`**: dañaría el ESP32. Para control automático definitivo, sustituir el módulo por un **driver MOSFET compatible con lógica de 3.3 V**. No cambiar el pin: el firmware ya usa `GPIO 23` (`PIN_PUMP` en `config.h`).

## 3. Pinout Oficial

El firmware usa este pinout exacto (**fuente única:** `firmware/pet_iot_feeder/config.h`). **Respétalo tal como está.**

| Componente | Pin ESP32 | Notas |
|---|---|---|
| **Servo SG90 (señal naranja)** | `GPIO 18` | PWM 50 Hz; rojo a `+5 V`, marrón a `GND` común |
| **HX711 DT** | `GPIO 32` | Datos de peso |
| **HX711 SCK** | `GPIO 33` | Reloj |
| **AJ-SR04M TRIG** | `GPIO 05` | Señal directa de 3.3 V, sin divisor |
| **AJ-SR04M ECHO** | `GPIO 19` | **Divisor 1 kΩ / 2 kΩ obligatorio** (5 V → ~3.3 V) |
| **Bomba / MOSFET `SIG`** | `GPIO 23` | Reservado para driver MOSFET 3.3 V (ver aviso) |

**Buses de alimentación:**

- **Riel rojo `+5 V`:** salida del interruptor, cable rojo del SG90, pin `5V` del AJ-SR04M, `VCC` y `VIN` del IRF520.
- **Riel azul `GND`:** negativo del DC Jack, un `GND` del ESP32, cable marrón del SG90, `GND` del HX711, `GND` del AJ-SR04M, ambos `GND` del IRF520 y el extremo libre de la resistencia de 2 kΩ.
- **`3V3` del ESP32:** **exclusivamente** `VCC` del HX711.
- **`VIN` del ESP32:** sin conexión mientras se programe por USB.

## 4. Diagrama de Conexiones

### 4.1 HX711 (balanza)

```
HX711 VCC -> 3V3 del ESP32   (NUNCA al riel de 5 V)
HX711 GND -> riel azul (GND común)
HX711 DT  -> GPIO 32
HX711 SCK -> GPIO 33

Celda de carga -> HX711:
  Rojo -> E+   Negro -> E-   Verde -> A+   Blanco -> A-
```

### 4.2 AJ-SR04M (nivel de agua)

```
AJ-SR04M 5V  -> riel rojo (+5 V)
AJ-SR04M GND -> riel azul (GND)
AJ-SR04M TRIG -> GPIO 05
AJ-SR04M ECHO -> resistencia 1 kOhm -> nodo -> GPIO 19
                                        |
                                  resistencia 2 kOhm
                                        |
                                      GND
```

La sonda debe ir **fuera del agua**, apuntando verticalmente a la superficie y sin inclinación hacia las paredes. Respetar la zona muerta; el manual reporta lecturas estables alrededor de **20 cm**.

### 4.3 Servo SG90

```
Servo rojo    -> riel rojo (+5 V, fuente externa)
Servo marrón  -> riel azul (GND común)
Servo naranja -> GPIO 18
```

### 4.4 Bomba con MOSFET IRF520

```
IRF520 SIG (pin pequeño)       -> GPIO 23
IRF520 VCC (pin pequeño)       -> riel rojo (+5 V)
IRF520 GND (pin pequeño)       -> riel azul (GND)
IRF520 VIN (bornera azul)      -> riel rojo (+5 V)
IRF520 GND (bornera azul)      -> riel azul (GND)

Bornera de salida:
  V+ -> cable rojo (+) de la bomba + cátodo del 1N4007 (franja plateada)
  V- -> cable negro (-) de la bomba + ánodo del 1N4007 (sin franja)
```

> El diodo **no** debe colocarse entre `VIN` y `GND`. Verificar polaridad de la bomba y del diodo antes de energizar.

### 4.5 DC Jack e interruptor general

1. Conectar el terminal `-` del DC Jack al riel azul (`GND`).
2. Soldar dos cables al interruptor basculante de 2 terminales (sin polaridad).
3. Unir el terminal `+` del DC Jack con el cable A de entrada del interruptor.
4. Llevar el cable B de salida del interruptor al riel rojo (`+5 V`).

Si los rieles de la protoboard están partidos en el centro, puentear ambas mitades con un jumper corto.

## 5. Configurar el Firmware

### 5.1 Crear archivo `secrets.h`

```powershell
cd C:\dev\pet-iot-feeder\firmware
copy pet_iot_feeder\secrets.example.h pet_iot_feeder\secrets.h
notepad pet_iot_feeder\secrets.h
```

### 5.2 Rellenar credenciales WiFi

```cpp
#define WIFI_SSID     "TU_RED_WIFI"
#define WIFI_PASSWORD "TU_CONTRASEÑA_WIFI"
```

Usar una red **2.4 GHz**.

### 5.3 Rellenar credenciales MQTT

```cpp
#define MQTT_HOST     "broker.emqx.io"  // debe coincidir con la app
#define MQTT_PORT     1883
#define MQTT_USER     ""               // vacío si no requiere
#define MQTT_PASSWORD ""               // vacío si no requiere
// DEVICE_ID se define en config.h ("pet-feeder-01"), NO en secrets.h.
```

### 5.4 Rellenar credenciales Firebase

```cpp
#define FIREBASE_API_KEY        "AIzaSyXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX"
#define FIREBASE_DATABASE_URL   "https://pet-iot-43fa6-default-rtdb.firebaseio.com"
#define FIREBASE_USER_EMAIL     "device@pet-iot-43fa6.com"
#define FIREBASE_USER_PASSWORD  "TU_CONTRASEÑA_DEL_DISPOSITIVO"
```

Guarda el archivo. **`secrets.h` NUNCA debe subirse a Git** (ya está en `.gitignore`). No lo modifiques desde esta guía salvo para completar tus credenciales locales.

### 5.5 Configurar alertas por correo (Google Apps Script)

```cpp
#define ALERT_EMAIL_URL "https://script.google.com/macros/s/TU_URL_APPS_SCRIPT/exec"
#define ALERT_EMAIL_KEY "PETIOT_ALERTA_2025"
#define ALERT_TO_EMAIL  "correo_destino@gmail.com"
#define ALERT_ENABLED   1
```

## 6. Calibración

El manual técnico **no da valores numéricos de calibración** para el factor HX711, ángulos/tiempos del servo ni caudal de la bomba. Los valores actuales de `config.h` son puntos de partida y deben ajustarse con el hardware real.

### 6.1 Calibración HX711 (celda de carga)

1. Abrir el monitor serie (115200 baudios) y subir el firmware sin peso sobre la balanza; el firmware tara automáticamente (`HX711_TARE_ON_BOOT`).
2. Colocar un peso conocido (p. ej. 1000 g) y anotar la lectura.
3. Ajustar `HX711_CALIBRATION_FACTOR` en `firmware/pet_iot_feeder/config.h` hasta que el monitor muestre el peso correcto. Referencia: `factor = lectura_cruda / peso_conocido`.
4. Ajustar `FOOD_TANK_CAPACITY_G` según el depósito real.

### 6.2 Calibración del sensor ultrasónico (agua)

1. Fijar la sonda vertical, fuera del agua, evitando paredes.
2. Verificar en monitor serie la distancia en cm (`waterDist_cm`). El manual reporta estabilidad alrededor de 20 cm.
3. Medir la distancia con el depósito **lleno** y ajustar `WATER_MIN_DIST_CM`.
4. Medir la distancia con el depósito **vacío** y ajustar `WATER_EMPTY_DIST_CM` (valor actual 20 cm = 200 mm).
5. Comprobar que `waterLevel` va de 0 % a 100 %.

### 6.3 Calibración de actuadores

- **Servo SG90:** ajustar `SERVO_ANGLE_CLOSED`, `SERVO_ANGLE_OPEN`, `SERVO_OPEN_MS` y, si hace falta, `SERVO_MIN_PULSE_US` / `SERVO_MAX_PULSE_US` en `config.h` hasta que la compuerta abra lo justo y cierre correctamente.
- **Bomba:** medir ml entregados en un tiempo conocido y ajustar `PUMP_ML_PER_SECOND` (valor inicial 30 ml/s) y `PUMP_ML_PER_PORTION` (50 ml). Si el caudal es bajo con el IRF520, no subir `GPIO 23` a 5 V: reemplazar el módulo por uno compatible con 3.3 V.

## 7. Ensamblaje y Prueba Escalonada (según manual)

### 7.1 Auditoría antes de energizar

- [ ] Rieles rojo y azul sin cortocircuito entre sí.
- [ ] Riel rojo: solo salida del interruptor, rojo del SG90, `5V` del AJ-SR04M, `VCC`/`VIN` del IRF520.
- [ ] Riel azul: negativo del DC Jack, `GND` del ESP32, marrón del SG90, `GND` del HX711, `GND` del AJ-SR04M, ambos `GND` del IRF520 y pata libre de la 2 kΩ.
- [ ] HX711 alimentado desde `3V3`, no desde 5 V.
- [ ] `ECHO` pasa por el divisor 1 kΩ / 2 kΩ antes del `GPIO 19`.
- [ ] Bomba: rojo en `V+`, negro en `V-`, franja del 1N4007 hacia `V+`.

### 7.2 Secuencia de encendido

1. Conectar el **USB** al ESP32.
2. Conectar la **fuente externa de 5 V** al DC Jack.
3. Accionar el **interruptor** a `I`.

Validar en este orden: comunicación del ESP32 → barrido del servo SG90 → tara y lectura del HX711 → distancia del AJ-SR04M → accionamiento de la bomba.

> Todo el cableado se hace con USB y fuente de 5 V **desconectados**. Solo la bomba y su manguera deben tocar el agua.

## 8. Compilar y Flashear

### Desde VS Code + PlatformIO (recomendado)

1. Abrir la carpeta `C:\dev\pet-iot-feeder\firmware`.
2. Conectar el ESP32 por USB.
3. Usar los botones `Build` (✓), `Upload` (→) y `Serial Monitor`.

### Desde terminal

```powershell
cd C:\dev\pet-iot-feeder\firmware
pio run -t clean
pio run -j 1
pio run -t upload
pio device monitor
```

## 9. Vincular el Dispositivo con la App

1. Abrir la app (login con tu cuenta Firebase).
2. Ir a `Configuración` o `Dispositivos` → `Vincular dispositivo`.
3. Ingresar el `DEVICE_ID` definido en `config.h` (por defecto `pet-feeder-01`).
4. Confirmar la vinculación.

En Firebase RTDB debe existir el vínculo `/users/{uid}/devices/pet-feeder-01` además de `/devices/pet-feeder-01/...`, porque las reglas lo exigen.

## 10. Probar Alertas por Correo

1. Bajar artificialmente el nivel de comida o agua (o esperar a que esté por debajo del umbral).
2. El ESP32 detectará el nivel bajo.
3. Deberías recibir un correo en `ALERT_TO_EMAIL`.
4. En la app: **Dashboard > Campanita (Avisos)**.

Los correos también se guardan en RTDB en `/devices/{deviceId}/alerts/{alertId}`.

## 11. Solución de Problemas

| Problema | Causa | Solución |
|---|---|---|
| No conecta WiFi | SSID/contraseña incorrectos o red 5 GHz | Verificar `secrets.h`; usar red 2.4 GHz |
| No conecta a Firebase | API Key/URL incorrectas o vínculo UID ausente | Verificar `FIREBASE_*` y `/users/{uid}/devices/{deviceId}` |
| No conecta MQTT | Broker caído o puerto incorrecto | Probar `broker.emqx.io:1883`; revisar Serial Monitor |
| Lectura errática HX711 | Cables sueltos o `VCC` mal alimentado | Revisar DT/SCK (`GPIO 32/33`) y que `VCC` esté en `3V3` |
| AJ-SR04M da 0 o valores raros | Divisor mal hecho, sonda inclinada o zona muerta | Verificar divisor 1 kΩ/2 kΩ → `GPIO 19`, sonda vertical y ~20 cm |
| Servo tiembla | Fuente insuficiente | Usar fuente externa 5 V con GND común |
| Bomba con poco caudal | IRF520 no satura con 3.3 V | No poner 5 V en `GPIO 23`; reemplazar por driver MOSFET 3.3 V |
| Bomba no enciende | MOSFET mal conectado, diodo o polaridad | Revisar `GPIO 23`, GND común, 1N4007 y `V+`/`V-` |
| Correo no llega | URL de Apps Script o clave incorrecta | Probar la URL; revisar Spam |
| App en modo demo | Firebase no inicializado | Ejecutar `flutterfire configure` (ver `docs/setup-firebase.md`) |

## 12. Checklist Final

- [ ] Pinout del manual aplicado (`18`, `32`, `33`, `05`, `19`, `23`)
- [ ] HX711 `VCC` en `3V3`; riel rojo solo para 5 V
- [ ] Divisor 1 kΩ/2 kΩ instalado antes del `GPIO 19`
- [ ] GND común y rieles sin cortocircuito
- [ ] Diodo 1N4007 con franja hacia `V+`
- [ ] `secrets.h` completo y **no versionado**
- [ ] Firmware compilado y flasheado sin errores
- [ ] WiFi + MQTT + Firebase conectados (logs Serial)
- [ ] Dispositivo vinculado desde la app, con `/users/{uid}/devices/{deviceId}`
- [ ] Datos visibles en Dashboard (niveles, estado)
- [ ] Dispensación manual y horarios funcionando
- [ ] Alertas por correo y avisos en la app
- [ ] Calibración HX711, ultrasónico, servo y bomba ajustada

## Notas Finales

- **ID único por dispositivo:** `DEVICE_ID` se define en `config.h`; si tienes varios dispensadores, usa valores distintos también en la app y RTDB.
- **Modo offline:** los horarios se ejecutan localmente en el ESP32 gracias a NTP.
- **Seguridad:** nunca compartas `secrets.h`, `google-services.json` ni credenciales SMTP.
- **Sin Blaze:** alertas por Google Apps Script (plan Spark).
