# Validación End-to-End — PET-IoT Feeder (Épico 11)

Plan y resultados de las pruebas de validación del sistema completo
(US-1001 … US-1006). El estado de cada caso refleja **qué se pudo probar en
este entorno** (app en **modo demo** + análisis estático) y **qué queda
pendiente de entorno real** (Firebase, broker MQTT y hardware físico).

## Leyenda de estados

| Símbolo | Significado |
|---|---|
| ✅ | Verificado en este entorno (demo/estático) |
| 🟡 | Parcialmente verificado (código/contrato revisado, sin ejecución real) |
| ⛔ | **Pendiente de entorno real** (requiere Firebase / broker / hardware) |

> **Principio de honestidad:** sin un proyecto Firebase, un broker MQTT y el
> ESP32 físicos, varias pruebas **no pueden ejecutarse realmente**. Se marcan
> como ⛔ o 🟡 en lugar de darlas por superadas.

---

## 1. Resumen de resultados

| ID | Caso | Resultado |
|---|---|---|
| US-1001 | Autonomía sin internet (horarios locales) | 🟡 código verificado · ⛔ prueba real |
| US-1002 | Flujo híbrido MQTT + RTDB tras reconexión | 🟡 código verificado · ⛔ prueba real |
| US-1003 | Alertas FCM + email end-to-end | ✅ lógica verificada (demo) · ⛔ ejecución real |
| US-1004 | Historial mensual (filtro por mes) | ✅ verificado (tests + UI) |
| US-1005 | Reglas RTDB y seguridad básica | ✅ revisadas · ⛔ reglas no desplegadas |
| US-1006 | `flutter analyze` / build + pinout | ✅ analyze/test/build · ⛔ firmware no compilado |

---

## 2. Casos de prueba detallados

### CP-01 · Autonomía sin internet (US-1001)

**Objetivo:** verificar que los horarios se ejecutan **localmente en el ESP32**
aunque se pierda la conexión a internet.

**Precondiciones:** ESP32 con hora NTP sincronizada al menos una vez;
horarios cargados desde `/devices/{deviceId}/schedules`; router accesible.

**Pasos:**
1. Sincronizar hora (NTP) y cargar al menos un horario con `enabled: true`.
2. Confirmar que el horario está en memoria local del ESP32.
3. **Desconectar internet** (deshabilitar WAN del router) manteniendo el ESP32
   encendido.
4. Esperar a la hora del horario.
5. Observar la dispensación física y los eventos en NVS/serial.

**Resultado esperado:** el ESP32 dispensa **sin internet**; la clave de
idempotencia `"YYYY-MM-DD:<scheduleId>"` (NVS) evita doble disparo incluso tras
reinicio; al reconectar, `state`/`events` se escriben en RTDB.

**Estado:** 🟡 **Contrato y lógica revisados** (`firmware/.../scheduler.cpp`,
NTP + idempotencia NVS, degradación si no hay hora válida). ⛔ La prueba física
requiere hardware + router.

---

### CP-02 · Flujo híbrido MQTT + RTDB tras reconexión (US-1002)

**Objetivo:** confirmar coherencia entre la telemetría MQTT en vivo y el estado
persistido en RTDB al reconectar.

**Pasos:**
1. Con el ESP32 online, provocar una dispensación manual desde la app.
2. Verificar el evento en `telemetry`/`status` (MQTT) y en
   `/devices/{deviceId}/state|events` (RTDB).
3. Cortar la red del ESP32 y luego reconectar.
4. Confirmar que `status` (LWT) marca offline y luego online, y que la app
   refresca niveles/último `lastSeen`.

**Resultado esperado:** la app consume streams RTDB **y** MQTT sin
inconsistencias; LWT refleja la desconexión; al reconectar se re-sincroniza.

**Estado:** 🟡 **Contrato verificado** (tópicos `petiot/v1/{deviceId}/…`, LWT
retained, `DashboardViewModel` fusiona RTDB + MQTT). ⛔ Requiere broker real.

---

### CP-03 · Alertas FCM + email end-to-end (US-1003)

**Objetivo:** validar el flujo completo de alerta ante nivel bajo.

**Pasos:**
1. Configurar `functions/.env` con credenciales SMTP (ver
   [`functions/README.md`](../functions/README.md)).
2. Definir umbrales en `/devices/{deviceId}/config/thresholds`
   (p. ej. `{ "food": 20, "water": 20, "cooldownMinutes": 30 }`).
3. Escribir en `/devices/{deviceId}/state` un `foodLevel` **por debajo** del
   umbral → disparar `onValueUpdated`.
4. Observar: push FCM al `/users/{uid}/fcmToken`, email al
   `/users/{uid}/email`, evento `low_food` en `/events`, y marca de tiempo en
   `/alerts/cooldown/food`.
5. Escribir de nuevo por debajo del umbral **dentro** del cooldown → **no** debe
   reenviar.
6. Superar el cooldown y volver a bajar → **sí** reenvía.

**Resultado esperado:** un push + un email por alerta, respetando cooldown por
`(deviceId + tipo)`.

**Estado:** ✅ **Lógica verificada de forma estática/compilada**
(`onValueUpdated` → `evaluateLevel` → FCM/email/cooldown; `tsc` compila sin
errores). ⛔ El envío real de FCM/email requiere proyecto Firebase + SMTP.

---

### CP-04 · Historial mensual (US-1004 / US-502 / US-503)

**Objetivo:** comprobar el filtrado del historial por **mes/año** y por **tipo**.

**Pasos:**
1. Abrir la pestaña **Historial**.
2. Seleccionar distintos meses en el selector (se alimenta de
   `availableMonths`).
3. Aplicar los chips de tipo: **Todos / Dispensaciones / Alertas / Errores**.
4. Verificar la gráfica "Eventos por día" y la lista filtradas.

**Resultado esperado:** la lista y la gráfica corresponden al mes **y** tipo
seleccionados; si no hay eventos, se muestra un estado vacío con mensaje.

**Estado:** ✅ **Verificado.** Tests automáticos
(`test/history_filter_test.dart`: `filterByMonth`, `filterByType`, meses
disponibles) en verde; UI con selector de mes y chips de tipo.

---

### CP-05 · Reglas RTDB y seguridad básica (US-1005)

**Objetivo:** asegurar que un usuario solo accede a sus datos y dispositivos.

**Pasos:**
1. Desplegar `database.rules.json` (`firebase deploy --only database`).
2. Con el usuario A, intentar leer/escribir `/users/{B}` → **denegado**.
3. Con A, intentar leer un dispositivo **no vinculado** → **denegado**.
4. Con A, leer/escribir `cmd`, `schedules`, `config` de **su** dispositivo →
   **permitido**.
5. Confirmar que el ESP32 (service account) escribe `state`/`events` aunque las
   reglas no lo permitan a clientes (bypass de cuenta de servicio).

**Resultado esperado:** aislamiento por usuario y por dispositivo.

**Estado:** ✅ **Reglas revisadas** (ver [`docs/reglas-rtdb.md`](./reglas-rtdb.md)).
⛔ El despliegue y las pruebas de denegación requieren proyecto Firebase real.

---

### CP-06 · Calidad: análisis, tests, build y pinout (US-1006)

**Pasos:**
1. `flutter analyze` → 0 issues.
2. `flutter test` → todas en verde.
3. `flutter build apk --debug` → APK generado.
4. `cd functions && npm install && npm run build` → `tsc` sin errores.
5. Revisión del **pinout** contra `docs/arquitectura.md` §7.

**Resultado esperado:** sin errores de análisis, tests y compilación.

**Estado:** ✅ Ver §3 más abajo (verificación ejecutada).

---

## 3. Verificación ejecutada (este entorno)

| Comando | Resultado |
|---|---|
| `flutter analyze` | ✅ **No issues found** |
| `flutter test` | ✅ **25/25 pruebas en verde** |
| `flutter build apk --debug` | ✅ `build/app/outputs/flutter-apk/app-debug.apk` |
| `functions`: `npm install` + `npm run build` | ✅ `tsc` sin errores (`lib/` generado) |
| Pinout `docs/arquitectura.md` §7 vs `config.h` | ✅ coincide (revisión estática) |

---

## 4. Pendientes de entorno real (no verificables en demo)

- [ ] **Firebase real**: `flutterfire configure`, desplegar Functions y Rules.
- [ ] **SMTP real** para el envío de correos (Gmail App Password o SendGrid).
- [ ] **Broker MQTT** (EMQX Cloud / HiveMQ) + credenciales.
- [ ] **Hardware ESP32**: compilar (`pio run -t clean && pio run -j 1`),
      calibrar HX711/bomba/servo y medir ECHO (~3.3 V con divisor 1 kΩ/2 kΩ).
- [ ] **Auditoría física según el manual**: rieles sin cortocircuito, HX711 a
      `3V3`, divisor antes del `GPIO 19`, diodo 1N4007 con cátodo hacia `V+` y
      sonda AJ-SR04M vertical fuera del agua (lecturas estables ~20 cm).
- [ ] Pruebas CP-01, CP-02, CP-03 y CP-05 sobre el sistema físico/desplegado.
- [ ] Medir latencia de alerta, entrega de push/email y comportamiento del LWT
      con cortes reales.

> Conclusión: el **contrato funcional** (modelos, servicios, repositorios,
> Cloud Functions y reglas) está implementado y compila; la **validación
> end-to-end definitiva** queda condicionada al entorno real.
