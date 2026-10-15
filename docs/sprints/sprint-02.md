# Sprint 2 — Control Remoto + Horarios

**Duración:** 2 semanas
**Capacidad estimada:** 36 SP
**Estado:** ✅ Cerrado (DONE)
**Objetivo:** habilitar el control manual remoto (dispensación configurable en
gramos/mililitros con confirmación y feedback) y la programación de horarios
sincronizados con el ESP32, sobre una integración MQTT robusta en la app.

---

## 1. Historias comprometidas

| ID | Historia | SP | Prioridad | Estado |
|---|---|---|---|---|
| US-203 | Estado de conexión online/offline del ESP32 | 2 | Must | ✅ DONE |
| US-204 | `lastSeen` + estado (`idle/dispensing/error/low`) | 2 | Must | ✅ DONE |
| US-301 | Dispensación manual de comida con cantidad configurable (g) | 5 | Must | ✅ DONE |
| US-302 | Dispensación manual de agua con cantidad configurable (ml) | 5 | Must | ✅ DONE |
| US-303 | Confirmación + feedback (éxito/error) | 2 | Should | ✅ DONE |
| US-304 | Feedback en tiempo real durante la dispensación | 2 | Could | ✅ DONE |
| US-401 | Crear horario (hora, días, target, cantidades) | 5 | Must | ✅ DONE |
| US-402 | Editar / activar / desactivar / eliminar horarios | 3 | Must | ✅ DONE |
| US-403 | Listado de horarios activos/inactivos | 2 | Must | ✅ DONE |
| US-404 | Sincronización horario → ESP32 (RTDB, persistente) | 5 | Must | ✅ DONE |
| US-405 | Estado de sincronización horario → ESP32 | 2 | Could | ✅ DONE |
| US-801 | Cliente MQTT con reconexión automática | 3 | Must | ✅ DONE |
| US-802 | Publicar comandos a `cmd` con QoS 1 | 2 | Must | ✅ DONE |

**Subtotal entregado:** 40 SP (se incluyen US-304 y US-405, de prioridad
Could, aprovechando la capacidad).

---

## 2. Detalle de implementación

### Dashboard — estado del dispositivo (US-203/204)
- `DeviceInfoCard` muestra icono/color de conexión (`online`/`offline`),
  estado MQTT de la app y versión de firmware.
- Se muestra el **estado** con icono, color y descripción
  (`StatusHelper.statusColor` / `statusIcon` / `statusDescription`) y el
  **último `lastSeen`** en formato absoluto + relativo
  (`StatusHelper.formatTimestamp` / `relativeTime`).
- El estado proviene del stream RTDB y del tópico MQTT `status` (LWT del ESP32).

### Dispensación manual configurable (US-301/302/303/304)
- Flujo: `showDispenseQuantityDialog` (slider 5–300 g/ml + presets + equivalencia
  en porciones) → `showDispenseConfirmDialog` ("¿Seguro?") → comando.
- `DashboardViewModel.dispenseFood({grams})` / `dispenseWater({ml})`.
- Publicación MQTT **QoS 1** en `petiot/v1/{deviceId}/cmd`:
  ```json
  {"action":"dispense_food","grams":150,"portions":3,
   "type":"dispense","target":"food","amount":150,"cmdId":"c_...","ts":...}
  ```
- Feedback inmediato (éxito/error) y **feedback en tiempo real**: mientras el
  dispositivo reporta `status=dispensing`, se muestra un indicador
  "Dispensando…" y los botones se deshabilitan (`isBusy`).

### Horarios (US-401/402/403/404/405)
- CRUD completo en RTDB (`/devices/{deviceId}/schedules/{id}`) con el contrato
  del firmware: `time`, `target`, `foodAmount_g`, `waterAmount_ml`,
  `days[1..7]`, `enabled`, `createdAt`, `updatedAt`.
- Listado **seccionado** en activos e inactivos (`activeSchedules` /
  `inactiveSchedules`).
- Sincronización: al guardar, el horario queda **pendiente** hasta que RTDB
  refleja la escritura (modo real) o se confirma tras un breve retardo
  (modo demo). Se muestra un banner de sincronización y un chip por tarjeta
  (`ScheduleViewModel.isPending(id)`).

### Integración MQTT en la app (US-801/802)
- `MqttService` con **reconexión por backoff exponencial** (1 s → 30 s),
  LWT de la app, y suscripción a `telemetry` y `status` (QoS 1).
- Todos los comandos se publican con **QoS 1** (`MqttQos.atLeastOnce`).

### Firmware (compatibilidad del contrato)
- `mqtt_helper.cpp` acepta `grams`/`ml` (app) y deriva `portions` con
  `FOOD_PORTION_G` / `PUMP_ML_PER_PORTION`, aplicando los topes
  `SERVO_MAX_PORTIONS` / `PUMP_MAX_PORTIONS`. Se mantiene compatibilidad con el
  formato `{type:"dispense", target, amount}`.

---

## 3. Entregables

- Dispensación manual configurable funcional vía MQTT (QoS 1) con confirmación y
  feedback en tiempo real.
- CRUD de horarios + sincronización con ESP32 sobre el contrato de RTDB.
- Integración MQTT robusta en la app (reconexión automática).
- Pruebas unitarias: contrato del modelo de horario, mapeo g/ml→porciones y
  formateo de estado.

---

## 4. Sprint Review

**Demo realizada:**
1. Dispensación de comida/agua eligiendo cantidad (slider + presets) y
   confirmación; indicador "Dispensando…" y feedback al finalizar.
2. Estado del dispositivo con color/icono y `lastSeen` legible.
3. Alta de un horario, edición, activación/desactivación, borrado y
   visualización de activos/inactivos con estado de sincronización.

**Feedback:**
- El flujo de confirmación evita dispensaciones accidentales; buena aceptación.
- Se sugiere documentar el mapeo porción para el calibrado real del hardware.

---

## 5. Sprint Retrospective

**¿Qué salió bien?**
- El **modo demo** simuló el ciclo `idle → dispensing → idle` y el consumo de
  tanque, permitiendo probar US-304 sin hardware.
- La verificación temprana (`flutter analyze` + tests) mantuvo la base limpia.

**¿Qué mejorar?**
- Documentar los factores de calibración (`FOOD_PORTION_G`, `PUMP_ML_PER_SECOND`)
  en el README para el laboratorio.

**Acciones para el Sprint 3:**
- Añadir calibración documentada y validación con el hardware real.
- Extender el historial de eventos al firmware (RTDB con timestamps UTC).

---

## 6. Métricas y verificación

- **Velocity:** 40 SP completados.
- **`flutter analyze`:** sin issues.
- **`flutter test`:** 11 pruebas, todas en verde.
- **`flutter build apk --debug`:** compila correctamente.
- **DoD compliance:** 100 % de las historias del sprint cumplen el checklist.
