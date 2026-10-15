# Sprint 4 — Cloud Functions (FCM + Email) + RTDB Rules + Validación y Cierre

**Duración:** 2 semanas
**Capacidad estimada:** 39 SP
**Estado:** ✅ Cerrado (DONE, con ejecución real de Firebase/SMTP/hardware pendiente)
**Objetivo:** cerrar las alertas automáticas (push FCM + email) mediante Cloud
Functions con umbrales configurables y cooldown, asegurar las reglas de RTDB,
consolidar el historial (filtro por mes y por tipo) y ejecutar la validación
end-to-end del sistema.

---

## 1. Historias comprometidas

| ID | Historia | SP | Prioridad | Estado |
|---|---|---|---|---|
| US-502 | Historial de alertas/errores filtrable por tipo | 2 | Must | ✅ DONE |
| US-503 | Filtro de historial por mes/año | 3 | Must | ✅ DONE |
| US-505 | Verificación de retención ≥ 1 mes | 1 | Should | ✅ DONE |
| US-601 | FCM alerta de comida baja | 5 | Must | ✅ código (⛔ runtime real) |
| US-602 | FCM alerta de agua baja | 5 | Must | ✅ código (⛔ runtime real) |
| US-603 | Email de alerta de nivel bajo | 5 | Must | ✅ código (⛔ runtime real) |
| US-604 | Umbrales configurables por dispositivo | 3 | Should | ✅ DONE |
| US-605 | Cooldown entre reenvíos | 2 | Should | ✅ DONE |
| US-901..906 | Cloud Functions (init, trigger, FCM, email, cooldown) + RTDB Rules | 9 | Must | ✅ DONE |
| US-1001..1006 | Pruebas, validación E2E y calidad | 4 | Must | ✅ plan/exec · ⛔ real (CP-01/02/03/05) |

**Subtotal del plan:** 39 SP · **Entregado en código/documentación:** 39 SP
(la ejecución real de FCM/email/hardware queda como pendiente de entorno).

> Nota de trazabilidad: en el desglose por épicos de `backlog.md`, Épico 10
> suma 22 SP y Épico 11 suma 15 SP; el **Sprint 4** los toma agrupados
> (9 SP + 4 SP) según el plan de sprint, por lo que el subtotal de plan es
> 39 SP. La implementación cubre todas las historias US-901…906 y US-1001…1006.

---

## 2. Entregables

### 2.1 Cloud Functions (`functions/`, Node 20 + TypeScript)

- Estructura versionada: `package.json`, `tsconfig.json`, `.env.example`,
  `.gitignore` y `src/` (`index.ts`, `alerts.ts`, `config.ts`,
  `notifications.ts`, `email.ts`).
- **US-902:** trigger `onValueUpdated` de RTDB **v2** (`us-central1`) sobre
  `/devices/{deviceId}/state`; compara `foodLevel`/`waterLevel` (before/after)
  y solo evalúa los que cambiaron (evita ruido por `lastSeen`).
- **US-903:** push **FCM** a `/users/{uid}/fcmToken` (uid desde
  `/devices/{deviceId}/info/ownerUid`, con fallback `/ownerUid`).
- **US-904:** **email** vía `nodemailer` con plantilla HTML en español; SMTP
  por variables `SMTP_*` (sin credenciales hardcodeadas).
- **US-905:** **cooldown** por `(deviceId + tipo)` persistido en
  `/devices/{deviceId}/alerts/cooldown/{food|water}` (por defecto 30 min), con
  marca **antes** de enviar para evitar ráfagas.
- Las alertas también se registran como eventos (`low_food`/`low_water`) en
  `/devices/{deviceId}/events/` → alimentan el historial (US-502).

### 2.2 Reglas RTDB (US-906) — `database.rules.json`

- `/users/{uid}`: solo el propio usuario.
- `/devices/{deviceId}`: solo el **dueño** (pertenencia vía
  `/users/{auth.uid}/devices/{deviceId}`).
- Escritura de `cmd`, `schedules` y `config` restringida al dueño.
- Lectura de `state`/`telemetry`/`events` restringida al dueño.
- Documentado que el **ESP32 usa service account → bypass de reglas**
  (ver [`docs/reglas-rtdb.md`](../reglas-rtdb.md)).
- Despliegue: `firebase deploy --only database`.

### 2.3 App Flutter (MVVM + Provider)

- **US-604:** pantalla **Umbrales de alerta** (comida %, agua %, cooldown)
  → `DeviceThresholds` + `ThresholdsViewModel` + `ThresholdsScreen`; persisteen
  `/devices/{deviceId}/config/thresholds` (memoria en modo demo).
- **US-502:** filtro por **tipo** en el historial
  (Todos/Dispensaciones/Alertas/Errores) con `HistoryTypeFilter`.
- **US-503:** filtro por **mes/año** (selector) — ya existente, reforzado.
- **US-505:** retención ≥ 1 mes documentada (los eventos no se purgan antes de
  un mes; el filtro se aplica sobre los timestamps).

### 2.4 Documentación

- `docs/validacion.md` — plan/casos E2E del épico 11.
- `docs/reglas-rtdb.md` — reglas y despliegue.
- `functions/README.md` — configuración SMTP y despliegue.
- `README.md` — sección Cloud Functions / RTDB Rules / estado del proyecto.
- `docs/resumen-proyecto.md` — cobertura de SP.

---

## 3. Sprint Review

**Demo (modo demo + análisis estático):**
1. **Cloud Functions**: recorrido del trigger `onValueUpdated` → umbrales →
   cooldown → FCM/email → evento; compilación `tsc` **sin errores**.
2. **Umbrales**: ajuste de comida/agua/cooldown en la app y persistencia en
   `/config/thresholds`.
3. **Historial**: selección de mes + chips de tipo; estados vacíos correctos.
4. **Reglas RTDB**: revisión del aislamiento por usuario y dispositivo.

**Feedback:**
- El cooldown persistido en RTDB (no en memoria) sobrevive a reinicios de la
  función → robusto.
- Separar `dispense`/`alert`/`error` mejora la lectura del historial.
- Se solicita **desplegar y probar** con proyecto Firebase y SMTP reales, y
  compilar el firmware en hardware.

---

## 4. Sprint Retrospective

**¿Qué salió bien?**
- La capa de datos ya existía (modelos/servicios/repositorios), por lo que
  umbrales e historial se extendieron sin retrabajo.
- TypeScript/`tsc` permitió validar los contratos de las Functions sin
  desplegar.
- Los tests (mes + tipo + umbrales) blindan la lógica pura.

**¿Qué mejorar?**
- El envío real de FCM/email **no** puede validarse sin proyecto Firebase y
  SMTP; queda como `⛔ pendiente de entorno real` (sin fingir despliegue).
- La toolchain de firmware (PlatformIO) sigue ausente en el equipo → la
  validación de autonomía es de contrato, no física.

**Acciones de cierre:**
- Crear el proyecto Firebase, `flutterfire configure`, desplegar Functions y
  Rules, y ejecutar `docs/validacion.md` en el sistema real.
- Instalar PlatformIO y compilar/subir el firmware.

---

## 5. Verificación y métricas

| Comando | Resultado |
|---|---|
| `flutter analyze` | ✅ No issues found |
| `flutter test` | ✅ 25/25 en verde |
| `flutter build apk --debug` | ✅ `app-debug.apk` |
| `functions`: `npm install` + `npm run build` | ✅ `tsc` sin errores |
| Despliegue Firebase | ⛔ **no ejecutado** (sin proyecto/credenciales) |

- **Velocity:** 39 SP comprometidos/entregados en código y documentación.
- **DoD compliance:** historias cumplen código/contratos/tests; el ítem
  "integración con Firebase/SMTP real" queda **pendiente de entorno**.

---

## 6. Pendientes de entorno real

- [ ] Crear proyecto Firebase real y `flutterfire configure`.
- [ ] `cd functions && npm install`, configurar `functions/.env`, `firebase deploy`.
- [ ] `firebase deploy --only database` y probar denegaciones (CP-05).
- [ ] Configurar SMTP real y validar email (CP-03).
- [ ] Broker MQTT real + credenciales.
- [ ] Compilar/flashear firmware y ejecutar CP-01/CP-02 con hardware.
- [ ] Medir latencia/entrega de alertas y comportamiento del LWT.
