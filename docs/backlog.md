# Product Backlog - PET-IoT Feeder (SCRUM)

## 1. Metodología

El desarrollo se rige bajo **SCRUM** con los siguientes lineamientos:

- **Product Owner (PO):** Responsable de priorizar el Product Backlog según valor para el proyecto académico.
- **Scrum Team:** 9 integrantes (ver README).
- **Sprint Duration:** 2 semanas (recomendado para alcance académico).
- **Estimación:** Story Points con **Secuencia Fibonacci** (1, 2, 3, 5, 8, 13).
- **Priorización:** **MoSCoW** (Must have, Should have, Could have, Won't have ahora).
- **Definition of Done (DoD):** Checklist común para validar completitud.
- **Ceremonias:** Sprint Planning, Daily (15 min), Sprint Review, Sprint Retrospective.

## 2. Definition of Done (DoD)

Una historia se considera **DONE** cuando:

- [ ] **Funcional:** Cumple todos los criterios de aceptación.
- [ ] **Código:** Sigue arquitectura **MVVM + Provider**, sin lógica de negocio en Views.
- [ ] **Revisado:** Code review interno realizado por al menos 1 integrante.
- [ ] **Testing:** Pruebas mínimas funcionales (manuales) documentadas. Si aplica unit/widget test, ejecutados.
- [ ] **Docs:** Actualizados archivos relevantes (`README.md`, `docs/arquitectura.md`, comentarios mínimos si necesario).
- [ ] **UI/UX:** Coherente con flujo definido.
- [ ] **Integración:** Funciona con Firebase/RTDB/MQTT según corresponda.
- [ ] **Sin secretos:** No hay credenciales, keys o `google-services.json` con datos sensibles.
- [ ] **Compila/ejecuta:** `flutter analyze` sin errores críticos (cuando aplique); firmware compila en Arduino/PlatformIO.
- [ ] **Trazable:** Referenciada a épico e ID de historia.

## 3. Product Backlog - Épicos y User Stories

### ÉPICO 1: Configuración Inicial & Repo
**Objetivo:** Bootstrap del repositorio, documentación base y lineamientos.

| ID | User Story | Prioridad | Story Points |
|---|---|---|---|
| US-001 | **Como** equipo, **quiero** tener README completo con descripción, objetivos, beneficios, stack y equipo, **para** entender el alcance del proyecto. | Must | 2 |
| US-002 | **Como** desarrollador, **quiero** contar con `docs/arquitectura.md` detallando MVVM, Firebase+MQTT, pinout y ADRs, **para** guiar implementación. | Must | 3 |
| US-003 | **Como** equipo SCRUM, **quiero** tener Product Backlog con épicos, historias, criterios, DoD y sprints, **para** planificar iterativamente. | Must | 2 |
| US-004 | **Como** desarrollador, **quiero** una guía `docs/setup-firebase.md` para crear proyecto Firebase desde cero, **para** configurar Auth/RTDB/FCM/Functions correctamente. | Must | 2 |

**Total Épico 1:** 9 SP

---

### ÉPICO 2: Autenticación & Gestión de Usuario
**Objetivo:** Login/registro con Firebase Auth, vinculación con dispositivo.

| ID | User Story | Prioridad | Story Points |
|---|---|---|---|
| US-101 | **Como** usuario, **quiero** registrarme e iniciar sesión con email/password, **para** acceder a mi dispensador. | Must | 5 |
| US-102 | **Como** usuario, **quiero** mantener sesión activa y cerrar sesión, **para** proteger mi cuenta. | Must | 2 |
| US-103 | **Como** usuario, **quiero** vincular mi dispositivo (`deviceId`) a mi cuenta, **para** visualizar solo mis dispositivos. | Must | 3 |
| US-104 | **Como** usuario, **quiero** iniciar sesión con Google (opcional), **para** agilizar acceso. | Could | 3 |

**Total Épico 2:** 13 SP

---

### ÉPICO 3: Dashboard de Monitoreo en Tiempo Real
**Objetivo:** Visualizar estado, niveles, conexión y última actividad.

| ID | User Story | Prioridad | Story Points |
|---|---|---|---|
| US-201 | **Como** usuario, **quiero** ver nivel de comida (%) y peso (g) en tiempo real, **para** saber cuándo reabastecer. | Must | 3 |
| US-202 | **Como** usuario, **quiero** ver nivel de agua (%) en tiempo real, **para** garantizar hidratación. | Must | 3 |
| US-203 | **Como** usuario, **quiero** visualizar estado de conexión (online/offline) del ESP32, **para** conocer disponibilidad. | Must | 2 |
| US-204 | **Como** usuario, **quiero** ver último `lastSeen` y estado (`idle/dispensing/error/low`), **para** diagnosticar rápidamente. | Must | 2 |
| US-205 | **Como** usuario, **quiero** ver indicadores visuales (colores/barras) según umbrales, **para** detectar alerta a simple vista. | Should | 2 |

**Total Épico 3:** 12 SP

---

### ÉPICO 4: Dispensación Manual Remota
**Objetivo:** Control bajo demanda vía MQTT + actualización RTDB.

| ID | User Story | Prioridad | Story Points |
|---|---|---|---|
| US-301 | **Como** usuario, **quiero** dispensar comida manualmente con cantidad configurable (g), **para** alimentar ahora. | Must | 5 |
| US-302 | **Como** usuario, **quiero** dispensar agua manualmente con cantidad configurable (ml), **para** hidratar ahora. | Must | 5 |
| US-303 | **Como** usuario, **quiero** confirmar acción y ver feedback (éxito/error), **para** evitar dispensaciones accidentales. | Should | 2 |
| US-304 | **Como** usuario, **quiero** recibir feedback en tiempo real durante dispensación, **para** tener visibilidad. | Could | 2 |

**Total Épico 4:** 14 SP

---

### ÉPICO 5: Programación de Horarios (Local en ESP32)
**Objetivo:** CRUD de horarios sincronizados con ESP32. Ejecución local garantizada.

| ID | User Story | Prioridad | Story Points |
|---|---|---|---|
| US-401 | **Como** usuario, **quiero** crear un horario (hora, días, target, cantidades), **para** automatizar alimentación/hidratación. | Must | 5 |
| US-402 | **Como** usuario, **quiero** editar/activar/desactivar/eliminar horarios, **para** ajustar programación. | Must | 3 |
| US-403 | **Como** usuario, **quiero** visualizar lista de horarios activos/inactivos, **para** tener control total. | Must | 2 |
| US-404 | **Como** usuario, **quiero** que los horarios se sincronicen al ESP32 y persistan localmente, **para** funcionar sin internet. | Must | 5 |
| US-405 | **Como** usuario, **quiero** ver estado de sincronización horario→ESP32, **para** validar cambios. | Could | 2 |

**Total Épico 5:** 17 SP

---

### ÉPICO 6: Historial de Actividades & Retención Mensual
**Objetivo:** Registro y consulta filtrable por mes.

| ID | User Story | Prioridad | Story Points |
|---|---|---|---|
| US-501 | **Como** usuario, **quiero** ver historial de dispensaciones (manual/local), **para** auditar alimentación. | Must | 3 |
| US-502 | **Como** usuario, **quiero** ver historial de alertas (bajo nivel, errores), **para** tomar acción oportuna. | Must | 3 |
| US-503 | **Como** usuario, **quiero** filtrar historial por **mes/año**, **para** revisar periodo específico. | Must | 3 |
| US-504 | **Como** usuario, **quiero** ver detalle de cada evento (timestamp, origen, cantidad, éxito), **para** trazabilidad completa. | Should | 2 |
| US-505 | **Como** usuario, **quiero** asegurar **retención ≥ 1 mes** de eventos, **para** cumplir requerimiento. | Should | 1 |

**Total Épico 6:** 12 SP

---

### ÉPICO 7: Notificaciones (FCM + Email) vía Cloud Functions
**Objetivo:** Alertas automáticas ante niveles bajos.

| ID | User Story | Prioridad | Story Points |
|---|---|---|---|
| US-601 | **Como** usuario, **quiero** recibir **notificación push FCM** al bajar nivel de comida < umbral, **para** reabastecer. | Must | 5 |
| US-602 | **Como** usuario, **quiero** recibir **notificación push FCM** al bajar nivel de agua < umbral, **para** reabastecer. | Must | 5 |
| US-603 | **Como** usuario, **quiero** recibir **email** de alerta ante nivel bajo, **para** tener respaldo fuera de app. | Must | 5 |
| US-604 | **Como** usuario, **quiero** configurar umbrales de alerta por dispositivo, **para** personalizar notificaciones. | Should | 3 |
| US-605 | **Como** sistema, **quiero** aplicar **cooldown** entre reenvíos de alerta, **para** evitar spam. | Should | 2 |

**Total Épico 7:** 20 SP

---

### ÉPICO 8: Firmware ESP32 (Horarios Locales + MQTT + RTDB)
**Objetivo:** Lógica embebida conforme a pinout y decisiones.

| ID | User Story | Prioridad | Story Points |
|---|---|---|---|
| US-701 | **Como** desarrollador, **quiero** configurar conexión Wi-Fi + reconexión automática, **para** mantener conectividad. | Must | 3 |
| US-702 | **Como** desarrollador, **quiero** integrar **PubSubClient** (MQTT) con LWT para online/offline, **para** detectar caídas. | Must | 5 |
| US-703 | **Como** desarrollador, **quiero** integrar **Firebase-ESP-Client** para escribir estado/eventos en RTDB, **para** sincronizar con app. | Must | 5 |
| US-704 | **Como** desarrollador, **quiero** implementar lectura HX711 (celda 5kg) y calibración básica, **para** estimar nivel/comida. | Must | 5 |
| US-705 | **Como** desarrollador, **quiero** implementar lectura AJ-SR04M con **divisor 1kΩ/2kΩ**, **para** medir nivel de agua con seguridad. | Must | 5 |
| US-706 | **Como** desarrollador, **quiero** controlar servo SG90 (GPIO18) y bomba en **GPIO23** con **diodo 1N4007**, **para** dispensar (driver MOSFET 3.3 V pendiente para control definitivo). | Must | 5 |
| US-707 | **Como** desarrollador, **quiero** sincronizar hora vía **NTP** y ejecutar **horarios localmente**, **para** autonomía sin internet. | Must | 8 |
| US-708 | **Como** desarrollador, **quiero** suscribirme a `petiot/v1/{deviceId}/cmd` y publicar `telemetry/status`, **para** comunicación bidireccional. | Must | 5 |
| US-709 | **Como** desarrollador, **quiero** guardar eventos/estado en RTDB con timestamps UTC, **para** trazabilidad. | Must | 3 |
| US-710 | **Como** desarrollador, **quiero** implementar idempotencia de disparo horario (fecha+scheduleId), **para** evitar duplicados. | Should | 3 |

**Total Épico 8:** 47 SP

---

### ÉPICO 9: Integración MQTT en App Móvil
**Objetivo:** Cliente MQTT para comandos/telemetría en vivo.

| ID | User Story | Prioridad | Story Points |
|---|---|---|---|
| US-801 | **Como** desarrollador, **quiero** configurar cliente MQTT con reconexión automática, **para** robustez. | Must | 3 |
| US-802 | **Como** desarrollador, **quiero** publicar comandos a `cmd` con QoS 1, **para** dispensación manual. | Must | 3 |
| US-803 | **Como** desarrollador, **quiero** suscribirme a `telemetry` y `status` (LWT), **para** actualizar UI en tiempo real. | Must | 3 |
| US-804 | **Como** desarrollador, **quiero** desacoplar MQTT en servicio/repositorio según MVVM, **para** mantener arquitectura. | Should | 2 |

**Total Épico 9:** 11 SP

---

### ÉPICO 10: Cloud Functions (FCM + Email) & RTDB Rules
**Objetivo:** Lógica serverless para alertas.

| ID | User Story | Prioridad | Story Points |
|---|---|---|---|
| US-901 | **Como** desarrollador, **quiero** inicializar Cloud Functions (Node/TypeScript) en repo, **para** versionar lógica. | Must | 2 |
| US-902 | **Como** desarrollador, **quiero** crear trigger `onWrite` para niveles → evaluar umbrales, **para** detectar alerta. | Must | 5 |
| US-903 | **Como** desarrollador, **quiero** enviar **FCM push** al token del usuario vinculado, **para** notificar app. | Must | 5 |
| US-904 | **Como** desarrollador, **quiero** enviar **email** vía SMTP (nodemailer) con plantilla básica, **para** notificar por correo. | Must | 5 |
| US-905 | **Como** desarrollador, **quiero** implementar **cooldown** por (deviceId+tipo alerta), **para** evitar spam. | Should | 3 |
| US-906 | **Como** desarrollador, **quiero** documentar y aplicar **reglas RTDB** mínimas seguras, **para** proteger datos. | Must | 2 |

**Total Épico 10:** 22 SP

---

### ÉPICO 11: Pruebas, Validación & Calidad
**Objetivo:** Verificación integral del sistema.

| ID | User Story | Prioridad | Story Points |
|---|---|---|---|
| US-1001 | **Como** equipo, **quiero** validar **autonomía sin internet** (horarios locales), **para** cumplir requerimiento clave. | Must | 3 |
| US-1002 | **Como** equipo, **quiero** validar **flujo híbrido** MQTT+RTDB tras reconexión, **para** asegurar coherencia. | Must | 3 |
| US-1003 | **Como** equipo, **quiero** probar alertas FCM+email end-to-end, **para** confirmar funcionamiento. | Must | 3 |
| US-1004 | **Como** equipo, **quiero** validar **historial mensual** (filtro por mes), **para** cumplir retención. | Must | 2 |
| US-1005 | **Como** equipo, **quiero** revisar reglas RTDB y seguridad básica, **para** mitigar riesgos. | Should | 2 |
| US-1006 | **Como** equipo, **quiero** ejecutar `flutter analyze` / build checks y revisión eléctrica pinout, **para** calidad. | Should | 2 |

**Total Épico 11:** 15 SP

---

## 4. Resumen por Épico (Story Points)

| Épico | Descripción | Total SP |
|---|---|---|
| E1 | Configuración Inicial & Repo | 9 |
| E2 | Autenticación & Gestión de Usuario | 13 |
| E3 | Dashboard Monitoreo Tiempo Real | 12 |
| E4 | Dispensación Manual Remota | 14 |
| E5 | Programación de Horarios (Local ESP32) | 17 |
| E6 | Historial Actividades & Retención Mensual | 12 |
| E7 | Notificaciones FCM + Email (Cloud Functions) | 20 |
| E8 | Firmware ESP32 (Horarios Locales + MQTT + RTDB) | 47 |
| E9 | Integración MQTT en App Móvil | 11 |
| E10 | Cloud Functions & RTDB Rules | 22 |
| E11 | Pruebas, Validación & Calidad | 15 |
| **TOTAL** | | **192 SP** |

## 5. Plan de Sprints

### SPRINT 1 (Objetivo: Fundamentos & Documentación) | Capacidad estimada: 25 SP

**Meta:** Tener base sólida: repo, arquitectura, backlog, guía Firebase. Preparar terreno para desarrollo.

**Historias seleccionadas:**

| ID | Story | SP | Prioridad |
|---|---|---|---|
| US-001 | README completo | 2 | Must |
| US-002 | docs/arquitectura.md completo | 3 | Must |
| US-003 | Product Backlog + SCRUM | 2 | Must |
| US-004 | docs/setup-firebase.md | 2 | Must |
| US-101 | Auth email/password (Flutter) | 5 | Must |
| US-102 | Sesión activa/cerrar sesión | 2 | Must |
| US-103 | Vinculación deviceId→usuario | 3 | Must |
| US-201 | Dashboard - Nivel comida tiempo real | 3 | Must |
| US-202 | Dashboard - Nivel agua tiempo real | 3 | Must |

**Subtotal Sprint 1:** 25 SP

**Entregables Sprint 1:**
- Documentación completa y versionada.
- Esqueleto Flutter con MVVM + Provider.
- Flujo Auth básico + vinculación dispositivo.
- Dashboard inicial con streams RTDB.

---

### SPRINT 2 (Objetivo: Control Remoto + Horarios) | Capacidad estimada: 36 SP

**Meta:** Habilitar control manual y programación de horarios sincronizados con ESP32.

**Historias seleccionadas:**

| ID | Story | SP | Prioridad |
|---|---|---|---|
| US-203 | Estado conexión online/offline | 2 | Must |
| US-204 | lastSeen + status dispositivo | 2 | Must |
| US-301 | Dispensación manual comida (MQTT) | 5 | Must |
| US-302 | Dispensación manual agua (MQTT) | 5 | Must |
| US-303 | Confirmación + feedback | 2 | Should |
| US-401 | Crear horario | 5 | Must |
| US-402 | Editar/activar/desactivar/eliminar | 3 | Must |
| US-403 | Listado horarios | 2 | Must |
| US-404 | Sincronización horario→ESP32 | 5 | Must |
| US-801 | Cliente MQTT app (reconexión) | 3 | Must |
| US-802 | Publicar cmd QoS1 | 2 | Must |

**Subtotal Sprint 2:** 36 SP

**Entregables Sprint 2:**
- Dispensación manual funcional vía MQTT.
- CRUD horarios + sincronización con ESP32.
- Integración MQTT robusta en app.

---

### SPRINT 3 (Objetivo: Firmware ESP32 Core + Historial) | Capacidad estimada: 40 SP

**Meta:** Desarrollar firmware núcleo: sensores, actuadores, MQTT, RTDB, horarios locales NTP.

**Historias seleccionadas:**

| ID | Story | SP | Prioridad |
|---|---|---|---|
| US-701 | Wi-Fi + reconexión | 3 | Must |
| US-702 | MQTT + LWT | 5 | Must |
| US-703 | Firebase-ESP-Client RTDB | 5 | Must |
| US-704 | HX711 + calibración básica | 5 | Must |
| US-705 | AJ-SR04M + divisor 1kΩ/2kΩ | 5 | Must |
| US-706 | Servo SG90 + bomba GPIO23 + 1N4007 | 5 | Must |
| US-707 | NTP + horarios locales idempotentes | 8 | Must |
| US-708 | Tópicos cmd/telemetry/status | 2 | Must |
| US-501 | Historial dispensaciones | 2 | Must |

**Subtotal Sprint 3:** 40 SP

**Entregables Sprint 3:**
- Firmware ESP32 funcional con pinout correcto.
- Ejecución local de horarios validada.
- Historial básico visible en app.

---

### SPRINT 4 (Objetivo: Notificaciones + Cloud Functions + Validación) | Capacidad estimada: 39 SP

**Meta:** Cerrar alertas, reglas, pruebas end-to-end y consolidación.

**Historias seleccionadas:**

| ID | Story | SP | Prioridad |
|---|---|---|---|
| US-502 | Historial alertas/errores | 2 | Must |
| US-503 | Filtro historial por mes/año | 3 | Must |
| US-505 | Verificación retención ≥1 mes | 1 | Should |
| US-601 | FCM alerta comida baja | 5 | Must |
| US-602 | FCM alerta agua baja | 5 | Must |
| US-603 | Email alerta nivel bajo | 5 | Must |
| US-604 | Umbrales configurables | 3 | Should |
| US-605 | Cooldown reenvíos | 2 | Should |
| US-901-906 | Cloud Functions + RTDB Rules | 9 | Must |
| US-1001-1006 | Pruebas, validación, calidad | 4 | Must |

**Subtotal Sprint 4:** 39 SP

**Total cubierto por 4 sprints:** 140 SP (se dejan 52 SP en backlog para iteraciones futuras: Google Auth opcional, mejoras UI, métricas, etc.).

## 6. Ceremonias SCRUM

| Ceremonia | Frecuencia | Duración | Propósito |
|---|---|---|---|
| **Sprint Planning** | Inicio de sprint | 2-3h | Seleccionar historias, aclarar criterios, estimar/aceptar alcance |
| **Daily Scrum** | Diario | 15 min | Sincronizar avances, impedimentos, próximos pasos |
| **Sprint Review** | Fin de sprint | 1-2h | Demo entregables, feedback equipo/docente |
| **Sprint Retrospective** | Fin de sprint | 1h | Lecciones aprendidas, mejoras proceso, acción concreta |

## 7. Seguimiento & Métricas

- **Burndown Chart** (ideal): Seguimiento SP restantes vs días sprint.
- **Velocity**: SP completados promedio por sprint (para ajustar capacidad).
- **Definition of Done compliance:** % historias marcadas DONE con checklist completo.
- **Cobertura funcional:** Validación contra objetivos específicos del informe.
- **Calidad:** `flutter analyze` limpio, firmware compila, reglas RTDB revisadas.