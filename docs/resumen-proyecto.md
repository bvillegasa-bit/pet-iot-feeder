# Resumen del Proyecto — PET-IoT Feeder

Documento de cierre que consolida el alcance, la cobertura de Story Points y el
estado de cada épico tras los **4 sprints**.

## 1. Visión general

**PET-IoT Feeder** es un dispensador inteligente de comida y agua para
mascotas, con app móvil Android (Flutter, MVVM + Provider) y firmware ESP32
(Arduino Framework). La comunicación es **híbrida**:

- **MQTT**: comandos de baja latencia y telemetría en vivo.
- **Firebase RTDB**: persistencia de estado, niveles, horarios e historial.
- **Firebase Auth + FCM + Cloud Functions**: autenticación y alertas (push + email).
- **Ejecución local de horarios en el ESP32** para autonomía sin internet (ADR-003).

## 2. Cobertura de Story Points

| Épico | Descripción | SP | Sprint | Estado |
|---|---|---|---|---|
| E1 | Configuración Inicial & Repo | 9 | S1 | ✅ |
| E2 | Autenticación & Gestión de Usuario | 13 | S1 (parcial) | ✅ base |
| E3 | Dashboard Monitoreo Tiempo Real | 12 | S1–S2 | ✅ |
| E4 | Dispensación Manual Remota | 14 | S2 | ✅ |
| E5 | Programación de Horarios (Local ESP32) | 17 | S2–S3 | ✅ |
| E6 | Historial & Retención Mensual | 12 | S3–S4 | ✅ |
| E7 | Notificaciones FCM + Email | 20 | S4 | ✅ código · ⛔ runtime |
| E8 | Firmware ESP32 | 47 | S3 | ✅ código · ⛔ hardware |
| E9 | Integración MQTT en App | 11 | S2 | ✅ |
| E10 | Cloud Functions & RTDB Rules | 22 | S4 | ✅ código · ⛔ deploy |
| E11 | Pruebas, Validación & Calidad | 15 | S4 | ✅ plan · ⛔ E2E real |
| **TOTAL** | | **192** | | |

### Cobertura por sprint

| Sprint | Objetivo | SP |
|---|---|---|
| Sprint 1 | Fundamentos & Documentación | 25 |
| Sprint 2 | Control Remoto + Horarios | 36 |
| Sprint 3 | Firmware ESP32 Core + Historial | 40 |
| Sprint 4 | Notificaciones + Cloud Functions + Validación | 39 |
| **Cubierto en 4 sprints** | | **140** |
| Backlog restante (Google Auth, mejoras UI, métricas, etc.) | | 52 |

> Los 52 SP no planificados permanecen en el backlog para iteraciones futuras
> (US-104 Google Auth opcional, mejoras UX, métricas avanzadas).

## 3. Estado de entregables por capa

### 3.1 App Flutter (`lib/`)

- **Auth** (email/password, sesión, logout, vinculación `deviceId`).
- **Dashboard**: niveles de comida/agua en tiempo real, conexión online/offline,
  `lastSeen` + estado, indicadores por color.
- **Dispensación manual**: slider 5–300 + presets, confirmación y feedback,
  publicación MQTT QoS 1.
- **Horarios**: CRUD + sincronización con el ESP32 (contrato del firmware).
- **Historial**: filtro por **mes/año** y por **tipo** (dispensaciones/alertas/
  errores), gráfica de eventos por día.
- **Umbrales** (US-604): pantalla de configuración de umbrales + cooldown.

### 3.2 Firmware ESP32 (`firmware/pet_iot_feeder/`)

- Wi-Fi con reconexión, MQTT + LWT, Firebase-ESP-Client (RTDB).
- HX711 (celda 5 kg, `DT=32`/`SCK=33`, `VCC` a `3V3`) + AJ-SR04M (`TRIG=5`, `ECHO=19` con divisor 1 kΩ/2 kΩ).
- Servo SG90 (GPIO18) + bomba en GPIO23 con diodo 1N4007; pendiente de driver MOSFET compatible con 3.3 V para control automático.
- NTP + horarios locales idempotentes (NVS, clave `"YYYY-MM-DD:<scheduleId>"`).

### 3.3 Cloud (`functions/` + reglas)

- Trigger `onValueUpdated` sobre `state` → umbrales → cooldown → FCM + email.
- Reglas RTDB con aislamiento por usuario/dispositivo (US-906).

## 4. Verificación ejecutada

| Comando | Resultado |
|---|---|
| `flutter analyze` | ✅ No issues found |
| `flutter test` | ✅ 25/25 en verde |
| `flutter build apk --debug` | ✅ `app-debug.apk` |
| `functions`: `npm install` + `npm run build` | ✅ `tsc` sin errores |

## 5. Pendientes de entorno real

- Proyecto **Firebase** real + `flutterfire configure`; desplegar Functions y Rules.
- **SMTP real** para el email de alerta.
- **Broker MQTT** real (EMQX/HiveMQ).
- **Hardware ESP32**: compilar/flashear, calibrar sensores y ejecutar las
  validaciones físicas (CP-01, CP-02, CP-03, CP-05 de `docs/validacion.md`).

> El sistema está **completo a nivel de código, contratos y documentación**; la
> validación end-to-end definitiva queda condicionada al entorno real.
