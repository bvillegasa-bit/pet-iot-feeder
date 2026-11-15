# Guía para Conectar los Dispositivos IoT - Pet IoT Feeder

## 1. Objetivo

Esta guía te ayudará a conectar, configurar y probar el dispensador IoT Pet Feeder con el ESP32, sensores, actuadores y vincularlo con la app Flutter.

## 2. Materiales Necesarios

| Componente | Cantidad | Notas |
|---|---|---|
| ESP32 DevKit V1 | 1 | Placa principal |
| Celda de carga 5kg + módulo HX711 | 1 | Para medir peso de comida |
| Sensor ultrasónico JSN-SR04T | 1 | Para medir nivel de agua (impermeable) |
| Servomotor MG996R | 1 | Para abrir compuerta de comida |
| Módulo MOSFET IRF520 / Relé | 1 | Para controlar bomba de agua |
| Diodo 1N4007 | 1 | Protección de la bomba |
| Fuente 5V 3A | 1 | Alimentación adecuada |
| Protoboard / PCB | 1 | Para conexiones |
| Cables jumper macho-macho/hembra-macho | Varios | Conexiones |
| Resistencias 1kΩ y 2kΩ | 1 par | Divisor de voltaje para JSN-SR04T (5V -> 3.3V) |
| Tubería + bomba peristáltica/mini bomba 12V | 1 | Para dispensar agua |

## 3. Pinout Oficial

El firmware usa este pinout exacto. **Respétalo tal como está**.

| Componente | Pin ESP32 | Notas |
|---|---|---|
| **Servo MG996R** | GPIO18 | Señal PWM |
| **Bomba (MOSFET IRF520)** | GPIO19 | Control vía MOSFET |
| **HX711 DT** | GPIO25 | Data |
| **HX711 SCK** | GPIO26 | Clock |
| **JSN-SR04T TRIG** | GPIO27 | Trigger |
| **JSN-SR04T ECHO** | GPIO14 | Echo (con divisor 1k/2k) |

> **Importante:** El JSN-SR04T funciona a 5V, pero el ECHO debe ir a 3.3V del ESP32. Usa un divisor de voltaje con 1kΩ y 2kΩ.

## 4. Diagrama de Conexiones

### 4.1 HX711 (Balanza)

```
HX711 VCC -> 5V
HX711 GND -> GND
HX711 DT  -> GPIO25
HX711 SCK -> GPIO26
```

### 4.2 JSN-SR04T (Nivel de Agua)

```
JSN-SR04T VCC  -> 5V
JSN-SR04T GND  -> GND
JSN-SR04T TRIG -> GPIO27
JSN-SR04T ECHO -> GPIO14 (a través de divisor 1k/2k hacia 3.3V)
```

**Divisor para ECHO:**
- ECHO (5V) -> Resistencia 1kΩ -> GPIO14 (3.3V)
- GPIO14 -> Resistencia 2kΩ -> GND

### 4.3 Servo MG996R

```
Servo VCC (Rojo) -> 5V (fuente externa)
Servo GND (Marrón/Negro) -> GND común
Servo SIG (Amarillo/Naranja) -> GPIO18
```

> Usa una fuente externa para el servo. El ESP32 no puede alimentar el MG996R directamente.

### 4.4 Bomba con MOSFET IRF520

```
IRF520 VCC -> 12V/5V según bomba
IRF520 GND -> GND común
IRF520 SIG -> GPIO19
Diodo 1N4007 en paralelo con la bomba (cátodo al +, ánodo al -)
```

**Importante:** Todos los componentes deben compartir el mismo GND.

## 5. Configurar el Firmware

### 5.1 Crear archivo `secrets.h`

Abre una terminal en la carpeta del firmware:

```powershell
cd C:\dev\pet-iot-feeder\firmware
copy pet_iot_feeder\secrets.example.h pet_iot_feeder\secrets.h
notepad pet_iot_feeder\secrets.h
```

### 5.2 Rellenar credenciales WiFi

```cpp
// ------------------------------ WiFi ------------------------------------------
#define WIFI_SSID     "TU_RED_WIFI"
#define WIFI_PASSWORD "TU_CONTRASEÑA_WIFI"
```

### 5.3 Rellenar credenciales MQTT

Si vas a usar un broker MQTT propio o público:

```cpp
// ------------------------------ MQTT ------------------------------------------
#define MQTT_HOST     "broker.emqx.io"  // debe coincidir con la app (app_config.dart)
#define MQTT_PORT     1883
#define MQTT_USER     ""               // dejar vacío si no requiere
#define MQTT_PASSWORD ""               // dejar vacío si no requiere
// DEVICE_ID se define en config.h ("pet-feeder-01"), NO en secrets.h.
// Debe coincidir con el deviceId registrado en la app.
```

### 5.4 Rellenar credenciales Firebase

Necesitarás los datos que obtuviste de Firebase:

```cpp
// ------------------------------ Firebase RTDB --------------------------------
#define FIREBASE_API_KEY        "AIzaSyXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX"
#define FIREBASE_DATABASE_URL   "https://pet-iot-43fa6-default-rtdb.firebaseio.com"

// Usuario de servicio creado en Firebase Auth
#define FIREBASE_USER_EMAIL     "device@pet-iot-43fa6.com"
#define FIREBASE_USER_PASSWORD  "TU_CONTRASEÑA_DEL_DISPOSITIVO"
```

### 5.5 Configurar alertas por correo (Google Apps Script)

```cpp
// ------------------------------ Alertas por correo ----------------------------
#define ALERT_EMAIL_URL "https://script.google.com/macros/s/TU_URL_APPS_SCRIPT/exec"
#define ALERT_EMAIL_KEY "PETIOT_ALERTA_2025"
#define ALERT_TO_EMAIL  "correo_destino@gmail.com"
#define ALERT_ENABLED   1
```

Guarda el archivo. **`secrets.h` NUNCA debe subirse a Git** (ya está en `.gitignore`).

## 6. Calibración

### 6.1 Calibración HX711 (Celda de carga)

1. Abre `Serial Monitor` desde PlatformIO
2. Sube el firmware sin peso sobre la balanza
3. Anota el valor que aparece (offset)
4. Coloca un peso conocido (ej. 100g) y anota la lectura
5. Calcula el `CALIBRATION_FACTOR` en `config.h` o ajusta directamente

En `pet_iot_feeder.ino` / `hx711_helper.cpp` encontrarás:

```cpp
#define CALIBRATION_FACTOR  2280.0  // Ajustar según tu balanza
```

Prueba con diferentes pesos hasta obtener valores cercanos a la realidad.

### 6.2 Calibración bomba de agua (ml/segundo)

1. Coloca un recipiente graduado bajo la salida de la bomba
2. Activa la bomba por 5 segundos manualmente desde la app o desde código
3. Mide los ml que salieron
4. Calcula: `ml_por_segundo = ml_obtenidos / 5`

Actualiza en `config.h`:

```cpp
#define PUMP_ML_PER_SECOND 30.0  // Ajustar según tu bomba
```

### 6.3 Calibración servo (compuerta)

El ángulo de apertura/cierre puede variar según tu montaje. Ajusta `SERVO_OPEN_ANGLE` y `SERVO_CLOSE_ANGLE` en `config.h` hasta que la compuerta abra lo justo para dispensar y cierre correctamente.

## 7. Compilar y Flashear

### Desde VS Code + PlatformIO (Recomendado)

1. Abre VS Code
2. `Archivo > Abrir carpeta` → `C:\dev\pet-iot-feeder\firmware`
3. Espera a que PlatformIO cargue
4. Conecta el ESP32 por USB
5. Pulsa `Build` (✓) para compilar
6. Pulsa `Upload` (→) para flashear
7. Pulsa `Serial Monitor` (🔌) para ver logs

### Desde Terminal con PlatformIO CLI

```powershell
cd C:\dev\pet-iot-feeder\firmware
pio run
pio run --target upload
pio device monitor
```

## 8. Vincular el Dispositivo con la App

### 8.1 Desde la app Flutter

1. Abre la app (login con tu cuenta Firebase)
2. Ve a `Configuración` o `Dispositivos`
3. Pulsa `Vincular dispositivo`
4. Ingresa el `DEVICE_ID` que pusiste en `secrets.h` (ej. `pet-feeder-01`)
5. Confirma la vinculación

### 8.2 Verificar en Firebase

Ve a [console.firebase.google.com/project/pet-iot-43fa6/database/data](https://console.firebase.google.com/project/pet-iot-43fa6/database/data)

Deberías ver la ruta:

```text
/devices/pet-feeder-01/state
```

Con datos como:
- `foodLevelPercent`
- `waterLevelPercent`
- `status`
- `lastSeen`

## 9. Probar Alertas por Correo

1. Baja artificialmente el nivel de comida o agua (o espera a que esté por debajo del umbral)
2. El ESP32 detectará el nivel bajo
3. **Deberías recibir un correo** en `ALERT_TO_EMAIL`
4. En la app, abre el **Dashboard > Campanita (Avisos)** y verás la alerta con fecha/hora

Los correos también se guardan en RTDB en:

```text
/devices/{deviceId}/alerts/{alertId}
```

## 10. Solución de Problemas

| Problema | Causa | Solución |
|---|---|---|
| **No conecta WiFi** | SSID/contraseña incorrectos | Verifica `secrets.h`. Usa red 2.4GHz (ESP32 no soporta 5GHz bien) |
| **No conecta a Firebase** | API Key/URL incorrectos o usuario no creado | Verifica `FIREBASE_API_KEY`, `FIREBASE_DATABASE_URL` y el usuario en Firebase Auth |
| **No conecta MQTT** | Broker caído o puerto incorrecto | Prueba con `broker.emqx.io:1883`. Revisa logs en Serial Monitor |
| **Lectura errática HX711** | Cables sueltos o interferencia | Revisa conexiones DT/SCK. Calibra nuevamente |
| **JSN-SR04T da 0 o valores raros** | Divisor mal hecho o sin agua cerca | Verifica divisor 1k/2k. Mide a distancia correcta (20-400cm) |
| **Servo tiembla** | Fuente insuficiente | Usa fuente externa 5V 3A para el servo |
| **Bomba no enciende** | MOSFET mal conectado o diodo faltante | Revisa GPIO19, GND común y añade 1N4007 |
| **Correo no llega** | URL de Apps Script mal o clave incorrecta | Prueba la URL con PowerShell. Revisa carpeta Spam |
| **Aparece en modo demo en app** | Firebase no inicializado | Ejecuta `flutterfire configure` y usa `DefaultFirebaseOptions` (ya hecho) |

## 11. Checklist Final

- [ ] Todas las conexiones con pinout correcto
- [ ] `secrets.h` completo con todas las credenciales
- [ ] Firmware compilado y flasheado sin errores
- [ ] Conexión WiFi + MQTT + Firebase exitosa (logs en Serial)
- [ ] Dispositivo vinculado desde la app
- [ ] Datos visibles en Dashboard (niveles, estado)
- [ ] Dispensación manual funciona
- [ ] Horarios sincronizados
- [ ] Alerta por correo llega correctamente
- [ ] Avisos aparecen en la app
- [ ] Calibración HX711 y bomba ajustada

## Notas Finales

- **ID único por dispositivo:** Usa un `DEVICE_ID` distinto si tienes varios dispensadores
- **Modo offline:** Los horarios se ejecutan localmente en el ESP32 gracias a NTP, aunque pierda conexión momentánea
- **Seguridad:** Nunca compartas tu `secrets.h`, `google-services.json` o credenciales SMTP
- **Sin Blaze:** Todo lo anterior funciona con el plan **Spark** (gratis)

**Listo. Con esta guía puedes conectar todo paso a paso sin problema.**