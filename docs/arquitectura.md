# Arquitectura Técnica - PET-IoT Feeder

## 1. Visión General

**PET-IoT Feeder** es un sistema IoT que integra una aplicación móvil Android (Flutter + MVVM + Provider), un firmware embebido (ESP32 DevKit V1), Firebase (Auth, RTDB, FCM, Cloud Functions) y MQTT para lograr alimentación e hidratación automatizada, monitoreo remoto y alertas oportunas.

La comunicación es **híbrida**: **MQTT** para comandos de baja latencia y telemetría en vivo; **Firebase RTDB** para persistencia de estado, horarios, historial y asociación usuario-dispositivo. Los **horarios de dispensación se ejecutan localmente en el ESP32**, sincronizando hora vía NTP y garantizando autonomía ante pérdida de conectividad a internet.

## 2. Diagrama de Arquitectura General

```mermaid
graph TD
  A[App Móvil Flutter Android\nMVVM + Provider] -->|Auth, RTDB Streams| B[Firebase\nAuth / RTDB / FCM / Cloud Functions]
  A -->|Comandos MQTT| C[Broker MQTT Externo\nEMQX Cloud / HiveMQ]
  B -->|Triggers RTDB| D[Cloud Functions\nFCM + Email]
  D -->|Push| A
  D -->|Email| E[Usuario]
  C -->|Pub/Sub| F[ESP32 DevKit V1\nFirmware Arduino]
  F -->|Lee sensores| G[Sensores/Actuadores\nHX711 + JSN-SR04T + Servo + Bomba]
  F -->|Escribe/Lee estado| B[Firebase RTDB\nvia Firebase-ESP-Client]
  F -->|Pub/Sub| C
```

## 3. Diagrama MVVM - Capas de la App Móvil

```mermaid
graph LR
  V[View\nWidgets/Pantallas] --> VM[ViewModel\nChangeNotifier]
  VM --> R[Repositorio]
  R --> S1[Servicio Firebase\nAuth/RTDB/FCM]
  R --> S2[Servicio MQTT\nCliente MQTT]
  VM --> V
  S1 --> B[Firebase]
  S2 --> C[Broker MQTT]
```

**Principio clave:** Sin lógica de negocio en las **Views**. Toda la lógica reside en **ViewModel** y **Repositorio/Servicios**.

## 4. Flujo de Comunicación - Secuencias

### 4.1 Dispensación manual desde la App

```mermaid
sequenceDiagram
  autonumber
  actor U as Usuario
  participant App as Flutter App (ViewModel)
  participant MQTT as Broker MQTT
  participant ESP as ESP32
  participant RTDB as Firebase RTDB
  participant CF as Cloud Functions
  U->>App: Solicita dispensación manual (comida/agua/cantidad)
  App->>MQTT: PUB petiot/v1/{deviceId}/cmd {"type":"dispense","target":"food","amount":50,...}
  MQTT->>ESP: Entrega comando
  ESP->>ESP: Ejecuta actuador (Servo/Bomba) con control
  ESP->>RTDB: Escribe evento en /devices/{deviceId}/events/{eventId}
  ESP->>RTDB: Actualiza estado /devices/{deviceId}/state/...
  ESP->>MQTT: PUB petiot/v1/{deviceId}/telemetry con estado actualizado
  RTDB-->>App: Stream actualiza UI
  MQTT-->>App: Telemetría en vivo actualiza UI
```

### 4.2 Alerta de nivel bajo (comida o agua)

```mermaid
sequenceDiagram
  autonumber
  participant ESP as ESP32
  participant RTDB as Firebase RTDB
  participant CF as Cloud Functions (onValue/onWrite)
  participant FCM as Firebase Cloud Messaging
  participant App as App Móvil
  participant Mail as Servicio Email
  ESP->>ESP: Mide niveles (HX711 / JSN-SR04T)
  ESP->>RTDB: Actualiza /devices/{deviceId}/state/foodLevel|waterLevel
  RTDB->>CF: Trigger por cambio de valor
  CF->>CF: Evalúa umbrales configurados
  alt Nivel < Umbral
    CF->>FCM: Envía notificación push al token asociado
    FCM->>App: Recibe notificación (si app activa/background)
    CF->>Mail: Envía email de alerta al usuario vinculado
  end
```

## 5. Tópicos MQTT

El broker externo se recomienda **EMQX Cloud (free tier)** o **HiveMQ** para pruebas. Se utiliza **LWT (Last Will and Testament)** para detectar desconexión del ESP32.

| Tópico | Dirección | QoS | Retained | Descripción | Payload Ejemplo |
|---|---|---|---|---|---|
| `petiot/v1/{deviceId}/cmd` | App → ESP32 | 1 | No | Comandos remotos (dispensar manual, sync horarios, solicitar estado) | `{"cmdId":"c_001","type":"dispense","target":"food","amount":50,"ts":1759766400000}` |
| `petiot/v1/{deviceId}/telemetry` | ESP32 → App/Broker | 1 | No | Telemetría periódica (niveles, peso, distancia, estado actuadores) | `{"ts":1759766405000,"foodLevel":78,"waterLevel":65,"foodWeight_g":245,"waterDist_cm":12,"status":"ok"}` |
| `petiot/v1/{deviceId}/status` | ESP32 → App | 1 | Sí (recomendado) | Estado de conexión/dispositivo + LWT mirror | `{"online":true,"fw":"v1.0.0","ip":"192.168.1.100","rssi":-55,"lastSeen":1759766408000}` |

**LWT sugerido:** `petiot/v1/{deviceId}/status` con payload `{"online":false,"lastSeen":<ts>}` al desconectarse.

## 6. Modelo de Datos - Firebase RTDB

Se prioriza **Firebase Realtime Database (RTDB)** sobre Firestore por **compatibilidad con la librería Firebase-ESP-Client (mobizt)**, simplicidad para streaming en tiempo real desde Flutter y menor complejidad para actualizaciones frecuentes de estado desde ESP32.

### 6.1 Estructura de Paths Sugerida

```json
{
  "users": {
    "{uid}": {
      "displayName": "string",
      "email": "string",
      "devices": {
        "{deviceId}": true
      }
    }
  },
  "devices": {
    "{deviceId}": {
      "info": {
        "name": "PET Feeder 01",
        "model": "pet-iot-feeder",
        "fw": "v1.0.0",
        "registeredAt": 1759766400000,
        "ownerUid": "{uid}"
      },
      "state": {
        "foodLevel": 0,
        "waterLevel": 0,
        "foodWeight_g": 0,
        "waterDist_cm": 0,
        "status": "idle|dispensing|error|low",
        "lastSeen": 1759766408000,
        "online": true
      },
      "schedules": {
        "{scheduleId}": {
          "enabled": true,
          "time": "07:00",
          "target": "both|food|water",
          "foodAmount_g": 50,
          "waterAmount_ml": 50,
          "days": [1,2,3,4,5,6,7],
          "createdAt": 1759766409000,
          "updatedAt": 1759766410000
        }
      },
      "events": {
        "{eventId}": {
          "type": "dispense_food|dispense_water|manual_dispense|low_food|low_water|error|state_change",
          "origin": "local_schedule|manual_app|manual_button|system",
          "timestamp": 1759766411000,
          "amount_g": 50,
          "amount_ml": 50,
          "detail": "string opcional",
          "success": true
        }
      }
    }
  }
}
```

### 6.2 Entidades (Modelo Lógico)

| Entidad | Campos Clave | Descripción |
|---|---|---|
| **User** | uid, email, displayName, devices[] | Usuario autenticado con Firebase Auth |
| **Device** | deviceId, ownerUid, info, state | Dispositivo físico vinculado al usuario |
| **Schedule** | scheduleId, enabled, time, target, foodAmount_g, waterAmount_ml, days[] | Programación horaria (ejecutada **localmente** en ESP32) |
| **ActivityEvent** | eventId, type, origin, timestamp, amount_g/ml, detail, success | Historial de actividades. Filtrable por **mes** para retención ≥ 1 mes |

> **Historial mensual:** los eventos se guardan con `timestamp` (epoch ms/UTC). La app filtrará por año/mes para cumplir retención mínima de 1 mes (ampliable según necesidad).

## 7. Pinout ESP32 DevKit V1 (30 pines)

Conexiones definidas conforme a hardware exacto. **Usar alimentación 5V externa** para servo/bomba. **Common GND** entre ESP32, fuente 5V, protoboard.

| Componente | Pin ESP32 | Notas |
|---|---|---|
| **Servo MG996R** | GPIO 18 | PWM LEDC 50Hz. Alimentación 5V externa (NO alimentar desde 3.3V). |
| **MOSFET IRF520 (Bomba sumergible 5V 120L/h)** | GPIO 19 | Control digital (LOW/HIGH). Diodo **1N4007** en paralelo con bomba (protección flyback). |
| **HX711 - DT (Data)** | GPIO 25 | Entrada digital |
| **HX711 - SCK (Clock)** | GPIO 26 | Salida digital |
| **JSN-SR04T V3.0 - TRIG** | GPIO 27 | Trigger ultrasónico |
| **JSN-SR04T V3.0 - ECHO** | GPIO 14 | Echo ultrasónico. **Divisor resistivo 1kΩ/2kΩ** para bajar 5V→3.3V (nivel seguro). |
| **Fuente 5V DC 3A** | IN | Alimenta servo + bomba. **Interruptor KCD1-101** en línea de alimentación. |
| **GND Común** | GND | Unificar tierra ESP32 ↔ 5V ↔ MOSFET ↔ HX711 ↔ JSN-SR04T |

**Recomendaciones:** Verificar tensión ECHO con divisor, colocar 1N4007 correctamente (ánodo/cátodo) entre bornes bomba o según MOSFET, y asegurar capacidad suficiente de fuente 5V (servo MG996R + bomba pueden demandar picos).

## 8. Firmware ESP32

### 8.1 Framework y Librerías

| Librería | Propósito |
|---|---|
| **Arduino Framework (PlatformIO/Arduino IDE)** | Desarrollo firmware |
| **WiFi.h / WiFiClientSecure** | Conexión Wi-Fi |
| **PubSubClient** | Cliente MQTT |
| **Firebase-ESP-Client (mobizt)** | Integración Firebase RTDB/REST con ESP32 |
| **ESP32Servo** | Control servo MG996R con LEDC |
| **HX711** | Lectura celda de carga |
| **time.h / configTime** | Sincronización NTP para ejecución local de horarios |
| **Preferences** | Almacenamiento local de configuración/últimos horarios (respaldo offline) |

### 8.2 Lógica de Horarios Locales

- **Sincronización NTP:** Al arrancar, obtiene fecha/hora vía NTP (timezone configurado). Se reintenta ante fallo.
- **Ejecución 100% local:** Los horarios definidos en `/devices/{deviceId}/schedules/` se sincronizan desde RTDB hacia ESP32 (al iniciar/conexión y ante cambios). El disparo se evalúa contra hora local (RTC interno + NTP).
- **Autonomía sin internet:** Si Wi-Fi/MQTT/Firebase caen, el ESP32 mantiene lógica de horarios con hora sincronizada previamente (o reloj interno). Al recuperar conectividad, vuelve a sincronizar y actualiza estado/eventos a RTDB.
- **Idempotencia:** Control de "último disparo" por (scheduleId + fecha) para evitar duplicados.
- **Actualización dinámica:** Cambios en RTDB (habilitar/deshabilitar/editar horario) se reflejan en memoria local del ESP32 vía stream/listener.

## 9. Flujo de Notificaciones (FCM + Email)

Las notificaciones se generan **únicamente desde Cloud Functions** al detectar cambios relevantes en RTDB.

**Trigger:** `onUpdate`/`onWrite` sobre `/devices/{deviceId}/state/foodLevel` y `/devices/{deviceId}/waterLevel` (o al pasar umbral).

**Acciones:**

1. Leer nivel actual vs umbral configurado (`thresholdLowFood`, `thresholdLowWater`) por dispositivo/usuario.
2. Evitar reenvíos inmediatos (cooldown: ej. 30-60 min) para no spamear.
3. Obtener token FCM del usuario asociado (`/users/{uid}/fcmToken`).
4. Enviar **notificación push FCM** con título/cuerpo y datos (deviceId, type, level).
5. Enviar **email** (SMTP: Gmail App Password, SendGrid, Resend u otro permitido) al email del usuario (`/users/{uid}/email`).
6. Registrar evento de alerta en `/devices/{deviceId}/events/` (opcional desde Function o desde ESP32).

## 10. Reglas de Seguridad RTDB (Ejemplo)

> **Importante:** Ajustar reglas en Firebase Console al configurar. Ejemplo orientativo para desarrollo/controlado. Endurecer en producción.

```json
{
  "rules": {
    "users": {
      "$uid": {
        ".read": "$uid === auth.uid",
        ".write": "$uid === auth.uid"
      }
    },
    "devices": {
      "$deviceId": {
        ".read": "auth != null && root.child('users').child(auth.uid).child('devices').child($deviceId).exists()",
        ".write": "auth != null && root.child('users').child(auth.uid).child('devices').child($deviceId).exists()",
        "state": {
          ".read": "auth != null && root.child('users').child(auth.uid).child('devices').child($deviceId).exists()",
          ".write": "auth != null || true"
        },
        "events": {
          ".read": "auth != null && root.child('users').child(auth.uid).child('devices').child($deviceId).exists()",
          ".write": "auth != null || true"
        },
        "schedules": {
          ".read": "auth != null && root.child('users').child(auth.uid).child('devices').child($deviceId).exists()",
          ".write": "auth != null && root.child('users').child(auth.uid).child('devices').child($deviceId).exists()"
        }
      }
    }
  }
}
```

**Nota sobre escritura ESP32:** `state` y `events` permiten escritura sin `auth` desde ESP32 vía **Firebase-ESP-Client** (usa clave de base de datos / configuración de acceso). Las reglas deben considerar ese acceso restringido por ruta. En producción, validar con reglas más estrictas y considerar mecanismos de autenticación para dispositivo.

## 11. Estructura de Carpetas Flutter (MVVM)

Estructura propuesta para mantener separación de responsabilidades.

```text
lib/
├── core/
│   ├── constants/
│   ├── errors/
│   ├── extensions/
│   ├── network/
│   └── utils/
├── data/
│   ├── models/
│   │   ├── device_model.dart
│   │   ├── event_model.dart
│   │   ├── schedule_model.dart
│   │   └── user_model.dart
│   ├── datasources/
│   │   ├── firebase_auth_ds.dart
│   │   ├── firebase_rtdb_ds.dart
│   │   └── mqtt_ds.dart
│   └── repositories/
│       ├── auth_repository_impl.dart
│       ├── device_repository_impl.dart
│       └── schedule_repository_impl.dart
├── domain/
│   ├── entities/
│   ├── repositories/
│   └── usecases/
├── providers/
│   └── app_providers.dart
├── viewmodels/
│   ├── auth_viewmodel.dart
│   ├── dashboard_viewmodel.dart
│   ├── device_viewmodel.dart
│   ├── history_viewmodel.dart
│   └── schedule_viewmodel.dart
├── views/
│   ├── auth/
│   ├── dashboard/
│   ├── history/
│   ├── schedule/
│   ├── widgets/
│   └── home.dart
├── services/
│   ├── fcm_service.dart
│   └── navigation_service.dart
└── main.dart
```

**Capas:**

- **View**: UI puramente declarativa (Widgets). Escucha cambios de ViewModel vía `ChangeNotifier`.
- **ViewModel**: Estado de UI + lógica de presentación/orquestación. Inyecta repositorios.
- **Repository**: Abstracción entre ViewModel y fuentes de datos (Firebase/MQTT).
- **DataSource/Service**: Implementación concreta (streams, pub/sub, auth).
- **Domain** (opcional pero recomendado): `entities/usecases/repositories` para mantener independencia si se escala.

## 12. Decisiones Clave (ADR)

### ADR-001: Usar Firebase RTDB en lugar de Firestore

- **Contexto:** Necesitamos streaming en tiempo real bidireccional entre ESP32 y app móvil, con actualizaciones frecuentes (estado, niveles).
- **Decisión:** Elegir **Firebase Realtime Database (RTDB)**.
- **Justificación:** Alta compatibilidad con **Firebase-ESP-Client (mobizt)**, latencia baja para telemetría, estructura JSON plana ideal para IoT, menor fricción para escritura desde firmware embebido.
- **Consecuencias:** Menor granularidad en queries complejas vs Firestore; se compensa con paths bien definidos.

### ADR-002: Comunicación híbrida MQTT + RTDB

- **Contexto:** Requerimos tanto persistencia confiable como comandos de baja latencia y telemetría en vivo.
- **Decisión:** Usar **MQTT** para comandos (`cmd`) y telemetría en vivo (`telemetry/status`); **RTDB** para persistencia (`state`, `schedules`, `events`, `users/devices`).
- **Justificación:** MQTT optimizado para pub/sub IoT, menor overhead, entrega controlada con QoS. RTDB ofrece sincronización multiplataforma y facilidad con Cloud Functions.
- **Consecuencias:** Se mantiene coherencia entre canales (ESP32 escribe estado/eventos a RTDB; app consume streams RTDB + escucha MQTT).

### ADR-003: Horarios de dispensación ejecutados localmente en ESP32

- **Contexto:** Garantizar alimentación aún sin internet. Muchos sistemas dependen 100% de nube para disparo.
- **Decisión:** **Los horarios se ejecutan localmente** en el ESP32. App solo programa/consulta. Sincronización NTP.
- **Justificación:** Resiliencia (offline-first para ejecución), evita latencia crítica, reduce dependencia de broker/cloud en momento de disparo.
- **Consecuencias:** Requiere reloj sincronizado (NTP), almacenamiento local de horarios, lógica de idempotencia. Sincronización bidireccional con RTDB.

### ADR-004: MVVM + Provider sobre Riverpod/BLoC

- **Contexto:** Equipo académico con tiempo limitado. Necesidad de arquitectura clara, testeable y curva de aprendizaje adecuada.
- **Decisión:** Usar **MVVM + Provider** (package `provider`).
- **Justificación:** Suficiente para alcance académico, separación clara View/ViewModel, fácil integración con streams Firebase, documentación abundante, menor complejidad que BLoC/Riverpod para este proyecto.
- **Consecuencias:** Adecuado ahora. Si escala, migración a Riverpod factible.

## 13. Stack de Firmware - Resumen

- **Plataforma:** ESP32 DevKit V1 30 pines
- **IDE/Tooling:** Arduino IDE o PlatformIO
- **Red:** Wi-Fi 2.4GHz
- **Protocolo:** MQTT (QoS 1) + HTTPS (Firebase REST/SDK vía Firebase-ESP-Client)
- **Tiempo:** NTP (pool.ntp.org / configurado por región)
- **Logging/Debug:** Serial Monitor
- **Seguridad básica:** Credenciales Wi-Fi/MQTT/Firebase vía `secrets.h` (NO commitear credenciales)

## 14. Validación y Calidad

- **Autonomía:** Verificar ejecución de horario sin internet (desconectar router tras sincronizar).
- **Sincronización:** Comprobar coherencia estado entre RTDB, MQTT y App tras reconexión.
- **Alertas:** Validar FCM + email ante nivel < umbral con cooldown.
- **Historial:** Comprobar filtrado mensual por timestamp.
- **Seguridad:** Revisar reglas RTDB mínimas antes de compartir dispositivo.
- **Electrónica:** Medir niveles lógicos ECHO (divisor 1kΩ/2kΩ), protección 1N4007, GND común, capacidad 5V 3A.