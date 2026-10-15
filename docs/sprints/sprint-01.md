# Sprint 1 — Fundamentos & Documentación

**Duración:** 2 semanas
**Capacidad estimada:** 25 SP
**Estado:** ✅ Cerrado (DONE)
**Objetivo:** Tener una base sólida del proyecto: repositorio, arquitectura, backlog
y guía de Firebase; además del esqueleto Flutter con MVVM + Provider, autenticación
básica con vinculación de dispositivo y dashboard inicial con streams RTDB.

---

## 1. Historias comprometidas

| ID | Historia | SP | Prioridad | Estado |
|---|---|---|---|---|
| US-001 | README completo (descripción, objetivos, stack, equipo) | 2 | Must | ✅ DONE |
| US-002 | `docs/arquitectura.md` (MVVM, Firebase+MQTT, pinout, ADRs) | 3 | Must | ✅ DONE |
| US-003 | Product Backlog con épicos, DoD y plan de sprints | 2 | Must | ✅ DONE |
| US-004 | `docs/setup-firebase.md` (Auth/RTDB/FCM/Functions) | 2 | Must | ✅ DONE |
| US-101 | Registro/login email+password (Firebase Auth) | 5 | Must | ✅ DONE |
| US-102 | Sesión activa persistente + cerrar sesión | 2 | Must | ✅ DONE |
| US-103 | Vinculación `deviceId` → cuenta de usuario | 3 | Must | ✅ DONE |
| US-201 | Dashboard — nivel de comida en tiempo real | 3 | Must | ✅ DONE |
| US-202 | Dashboard — nivel de agua en tiempo real | 3 | Must | ✅ DONE |

**Subtotal entregado:** 25 / 25 SP.

---

## 2. Criterios de aceptación cumplidos

- **US-001:** README con descripción, objetivos, beneficios, stack y equipo. ✅
- **US-002:** Arquitectura MVVM documentada, decisión híbrida **MQTT + RTDB**
  (ADR-002), ejecución local de horarios en ESP32 (ADR-003), pinout exacto y
  contratos de tópicos/rutas. ✅
- **US-003:** Backlog con 11 épicos, 45+ historias, DoD y plan de 4 sprints. ✅
- **US-004:** Guía paso a paso para crear el proyecto Firebase (Auth, RTDB,
  FCM, Cloud Functions, reglas). ✅
- **US-101:** Pantallas de login/registro; `AuthService` + `AuthRepository` +
  `AuthViewModel` (sin lógica en Views). ✅
- **US-102:** Persistencia de sesión al reabrir la app y cierre de sesión. ✅
- **US-103:** Vinculación del `deviceId` al `uid` del usuario; el dashboard solo
  lee los dispositivos del usuario. ✅
- **US-201/202:** Dashboard con `LevelIndicatorCard` alimentado por
  `DeviceRepository.watchDevice` (stream RTDB en tiempo real). ✅

---

## 3. Entregables

- Documentación completa y versionada (`README.md`, `docs/arquitectura.md`,
  `docs/backlog.md`, `docs/setup-firebase.md`).
- Esqueleto Flutter con arquitectura **MVVM + Provider**:
  - `lib/core/` (config, constantes, errores, theme, utils).
  - `lib/data/` (models, services, repositories).
  - `lib/ui/` (views, viewmodels, widgets).
- Flujo de autenticación + vinculación de dispositivo.
- Dashboard inicial con niveles en tiempo real (modo real y modo demo).

---

## 4. Sprint Review

**Demo realizada:** navegación login → dashboard; visualización de niveles de
comida/agua desde el stream de RTDB; modo demo cuando Firebase no está
configurado.

**Feedback del docente/equipo:**
- La separación MVVM quedó clara y sin lógica de negocio en las Views.
- Se solicitó reforzar los indicadores visuales por umbrales (color/etiqueta),
  lo que se aborda como parte del Epico 3 en sprints posteriores.

---

## 5. Sprint Retrospective

**¿Qué salió bien?**
- La arquitectura y los contratos (RTDB/MQTT, pinout) se definieron antes de
  codificar, evitando retrabajos.
- El **modo demo** permitió probar la UI sin depender de Firebase real.

**¿Qué mejorar?**
- Automatizar antes las verificaciones (`flutter analyze` / tests) en cada
  entregable.

**Acción concreta para el Sprint 2:**
- Mantener `flutter analyze` limpio y agregar pruebas unitarias a medida que se
  implementan las historias.

---

## 6. Métricas

- **Velocity:** 25 SP completados.
- **DoD compliance:** 100 % de las historias del sprint cumplen el checklist.
- **Calidad:** `flutter analyze` sin errores.
