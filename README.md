# PET-IoT Feeder

![Flutter](https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white)
![Firebase](https://img.shields.io/badge/Firebase-FFCA28?style=for-the-badge&logo=firebase&logoColor=black)
![MQTT](https://img.shields.io/badge/MQTT-660066?style=for-the-badge&logo=mqtt&logoColor=white)
![ESP32](https://img.shields.io/badge/ESP32-353535?style=for-the-badge&logo=espressif&logoColor=white)
![Arduino](https://img.shields.io/badge/Arduino-00979D?style=for-the-badge&logo=arduino&logoColor=white)
![Android](https://img.shields.io/badge/Android-3DDC84?style=for-the-badge&logo=android&logoColor=white)

## 1. Descripción del Proyecto

**PET-IoT Feeder** es un sistema de alimentación y hidratación automatizada para mascotas, basado en IoT (Internet de las Cosas). El proyecto tiene como finalidad solucionar la problemática que enfrentan los dueños de mascotas cuando deben ausentarse de casa por periodos prolongados, lo que genera incumplimiento de horarios de alimentación, depósitos vacíos sin aviso oportuno y el uso de dispensadores tradicionales sin monitoreo remoto.

### 1.1 Problema identificado

Los dueños de mascotas, al salir de casa por trabajo, estudios o viajes, enfrentan dificultades para mantener una alimentación e hidratación regulares y controladas. Esto puede ocasionar:

- Alteraciones en el ritmo alimenticio de la mascota.
- Ansiedad o estrés por hambre/sed.
- Problemas gastrointestinales derivados de comidas irregulares o excesivas.
- Desperdicio de alimento por sobre-dispensación.
- Falta de información oportuna sobre el estado de los depósitos.

### 1.2 Solución propuesta

Se propone el desarrollo de un dispensador inteligente IoT que permite:

- **Programar horarios de alimentación** que se ejecutan localmente en el ESP32 (garantizando su funcionamiento incluso sin conexión a internet).
- **Dispensar comida y agua de forma controlada y segura** mediante servo SG90 y bomba sumergible.
- **Monitorear en tiempo real** los niveles de comida y agua a través de una aplicación móvil Android desarrollada en Flutter.
- **Alertar oportunamente** al usuario cuando los niveles estén bajos mediante notificaciones push (FCM) y correo electrónico.
- **Control manual remoto** desde la aplicación móvil.
- **Registrar y visualizar el historial de actividades** (dispensaciones, alertas, cambios de nivel y errores) con retención mensual.

## 2. Objetivos

### Objetivo General

Diseñar y desarrollar un sistema IoT para la alimentación y hidratación automatizada de mascotas, que permita el monitoreo, control y programación remota, garantizando su funcionamiento autónomo ante pérdida de conectividad a internet.

### Objetivos Específicos

1. Diseñar la arquitectura hardware y electrónica del dispensador utilizando ESP32, servo SG90, celda de carga HX711, sensor AJ-SR04M y bomba sumergible 5 V.
2. Desarrollar el firmware del ESP32 (Arduino Framework) para ejecutar horarios localmente, leer sensores, controlar actuadores y sincronizar estado con Firebase RTDB y MQTT.
3. Desarrollar la aplicación móvil Android en Flutter con arquitectura MVVM + Provider para monitoreo, programación de horarios, dispensación manual y visualización de historial.
4. Implementar la capa de comunicación híbrida (Firebase RTDB + MQTT) y notificaciones (FCM + email) mediante Cloud Functions para alertas de nivel bajo.
5. Validar la funcionalidad, autonomía y fiabilidad del sistema ante pérdidas de conexión a internet.

## 3. Beneficios del Proyecto

1. **Alimentación e hidratación en horario**: Garantiza comidas regulares, incluso con el dueño ausente.
2. **Control preciso de cantidades**: Evita sobre-dispensación o sub-dispensación.
3. **Alertas de niveles bajos**: Notificación oportuna (FCM + email) para reabastecer depósitos.
4. **Monitoreo remoto en tiempo real**: Consulta de niveles y estado desde cualquier lugar.
5. **Control remoto manual**: Dispensación bajo demanda desde la app móvil.
6. **Programación de horarios flexible**: Múltiples horarios configurables desde la app.
7. **Bienestar animal**: Reduce ansiedad, estrés y problemas gastrointestinales por alimentación irregular.
8. **Mayor precisión y menor error**: Optimización del porcionado (hasta ~88% menos errores frente a dispensación manual no controlada).
9. **Optimización del tiempo**: Libera al dueño de tareas rutinarias diarias.
10. **Mejora de higiene**: Dosificación controlada y registro de eventos.
11. **Menor desperdicio de alimento**: Control de porciones y monitoreo de consumo.
12. **Contribución a ODS 9**: Promueve la innovación, infraestructura resiliente y desarrollo tecnológico (Industria, Innovación e Infraestructura).

## 4. Objetivo de Desarrollo Sostenible (ODS)

Este proyecto contribuye al **ODS 9: Industria, Innovación e Infraestructura**, fomentando el desarrollo de soluciones tecnológicas IoT aplicadas a la mejora de la calidad de vida de mascotas y promoviendo innovación en sistemas embebidos y aplicaciones móviles.

## 5. Stack Tecnológico

| Capa | Tecnologías |
|---|---|
| **Aplicación Móvil** | [Flutter](https://flutter.dev/) (Dart), Arquitectura **MVVM + Provider** |
| **Autenticación** | [Firebase Auth](https://firebase.google.com/products/auth) (Email/Password; Google opcional en backlog) |
| **Base de Datos en Tiempo Real** | [Firebase Realtime Database (RTDB)](https://firebase.google.com/products/realtime-database) |
| **Notificaciones Push** | [Firebase Cloud Messaging (FCM)](https://firebase.google.com/products/cloud-messaging) |
| **Funciones en la Nube** | [Firebase Cloud Functions](https://firebase.google.com/products/functions) (Triggers RTDB para envío de FCM + Email) |
| **Comunicación IoT** | [MQTT](https://mqtt.org/) (Broker externo: EMQX Cloud / HiveMQ) |
| **Plataforma Embebida** | [ESP32 DevKit V1 (30 pines)](https://www.espressif.com/en/products/devkits/esp32-devkitc/overview) |
| **Firmware** | [Arduino Framework](https://www.arduino.cc/) |
| **Librerías ESP32** | PubSubClient, Firebase-ESP-Client (mobizt), ESP32Servo, HX711, NTP (configTime) |

## 6. Resumen de Hardware

| Componente | Descripción |
|---|---|
| **ESP32 DevKit V1 30 pines** | Microcontrolador principal con Wi-Fi/Bluetooth |
| **Protoboard MB-102** | Prototipado del circuito |
| **Servo SG90 (azul)** | Actuador para dispensación de alimento |
| **Bomba sumergible DC + manguera** | Dispensación de agua |
| **Driver MOSFET lógico 3.3 V** | Control de bomba en `GPIO 23` (el IRF520 del manual es referencia del prototipo; puede dar menor caudal) |
| **Diodo 1N4007** | Protección inductiva de la bomba (cátodo hacia `V+`) |
| **Celda de carga 5 kg** | Medición de peso de alimento (HX711) |
| **HX711** | Amplificador ADC 24-bit para celda de carga (`VCC` a `3V3`) |
| **Sensor AJ-SR04M (impermeable)** | Medición de nivel de agua (con divisor resistivo 1 kΩ/2 kΩ 5 V→3.3 V) |
| **Fuente 5 V DC + DC Jack** | Alimentación principal |
| **Interruptor basculante de 2 terminales** | Control de alimentación general |

> Ver detalles completos de pinout, conexiones y recomendaciones en [docs/arquitectura.md](./docs/arquitectura.md), el [manual técnico extraído](./docs/Manual_Tecnico_Ensamblaje_ESP32.md) y la [guía de conexión](./docs/GUIA_CONEXION_DISPOSITIVOS_IOT.md).

## 7. Arquitectura del Sistema

El sistema implementa una **comunicación híbrida Firebase + MQTT** con ejecución **local de horarios en ESP32** para garantizar autonomía ante caídas de internet.

- **MQTT**: Comandos de baja latencia (dispensación manual, actualización de horarios, requests de estado) y telemetría en vivo.
- **Firebase RTDB**: Persistencia de estado, niveles, horarios, historial de eventos y asociación de dispositivos a usuarios (decisión documentada en ADR).
- **Firebase Auth + FCM + Cloud Functions**: Autenticación, notificaciones push y alertas automáticas (FCM + email) ante niveles bajos.

Diagrama general, MVVM, flujos de comunicación, tópicos MQTT, modelo de datos RTDB y ADRs se encuentran detallados en: [**docs/arquitectura.md**](./docs/arquitectura.md).

## 8. Metodología de Desarrollo

El proyecto se desarrolla bajo la **metodología ágil SCRUM**, con énfasis en trazabilidad, definición clara de historias de usuario y planificación iterativa por sprints.

- **Product Backlog**, Épicos, User Stories (formato: *Como... quiero... para...*), Criterios de Aceptación, Story Points (Fibonacci), Prioridad **MoSCoW**, **Definition of Done (DoD)** y planificación de **4 Sprints** disponibles en: [**docs/backlog.md**](./docs/backlog.md).

## 9. Guía de Configuración

Para configurar el proyecto Firebase desde cero (Auth, RTDB, FCM, Cloud Functions), descargar `google-services.json` y ejecutar `flutterfire configure`, consulte: [**docs/setup-firebase.md**](./docs/setup-firebase.md).

## 10. Estructura del Repositorio

```text
pet-iot-feeder/
├── .gitignore
├── README.md
├── android/                  # Proyecto Android (Flutter)
├── lib/                      # App Flutter (arquitectura MVVM + Provider)
│   ├── core/                 # config, constantes, errores, theme, utils
│   ├── data/                 # models, services, repositories
│   └── ui/                   # views, viewmodels, widgets
├── firmware/
│   └── pet_iot_feeder/       # Firmware ESP32 (Arduino Framework)
├── functions/                # Cloud Functions (Node 20 + TypeScript) — alertas FCM + email
├── database.rules.json       # Reglas de seguridad RTDB
├── firebase.json             # Config de Firebase (functions + database + emuladores)
├── test/                     # Pruebas unitarias/widget
└── docs/
    ├── arquitectura.md
    ├── backlog.md
    ├── setup-firebase.md
    ├── reglas-rtdb.md
    ├── validacion.md
    └── sprints/
        ├── sprint-01.md
        ├── sprint-02.md
        ├── sprint-03.md
        └── sprint-04.md
```

### 10.1 Dispensación manual y horarios (Sprint 2)

- **Dispensación manual configurable:** el dashboard permite elegir la cantidad
  (gramos de comida o mililitros de agua) con un slider **5–300** y presets,
  confirmar la acción y ver feedback. El comando se publica por **MQTT QoS 1** en
  `petiot/v1/{deviceId}/cmd`.
- **Mapeo porción ↔ cantidad:** la app envía `grams`/`ml` y también `portions`,
  derivadas con `FOOD_PORTION_G = 50 g` y `PUMP_ML_PER_PORTION = 50 ml`. El
  firmware (`config.h`) acepta ambas y aplica los topes de seguridad. Ajustar
  estos factores al calibrar el hardware real.
- **Horarios:** CRUD en `/devices/{deviceId}/schedules/{id}` con el contrato del
  firmware (`time`, `target`, `foodAmount_g`, `waterAmount_ml`, `days[1..7]`,
  `enabled`). La **ejecución es local en el ESP32** (ADR-003); la app muestra el
  estado de sincronización tras cada cambio.

### 10.2 Firmware ESP32 (Sprint 3)

- **Wi-Fi + MQTT:** reconexión no bloqueante; **LWT** retained para
  `online/offline`; suscripción a `cmd` y publicación de `telemetry`/`status`.
- **Firebase RTDB:** estado (`state`) y eventos (`events`) con **timestamps
  UTC** (epoch ms) vía Firebase-ESP-Client.
- **Sensores:** HX711 (celda 5 kg, `DT=32`/`SCK=33`, `VCC` a `3V3`, factor de
  calibración editable) y AJ-SR04M (`TRIG=5`, `ECHO=19` con divisor 1 kΩ/2 kΩ).
- **Actuadores:** servo SG90 (GPIO18) y bomba en GPIO23 con diodo 1N4007;
  el control automático requiere un driver MOSFET compatible con 3.3 V.
- **Horarios locales (ADR-003):** sincronización NTP (una vez) + ejecución
  **offline**; **idempotencia** persistida en NVS con clave
  `"YYYY-MM-DD:<scheduleId>"` (evita duplicados incluso tras reinicio).
- **Historial:** la app muestra las dispensaciones leídas de RTDB
  (`HistoryScreen`), con filtro por mes ya disponible.

> Guía de librerías, cableado, calibración y pines: [`firmware/README.md`](./firmware/README.md).
> ⚠️ La **compilación en hardware** (`pio run`) queda pendiente de ejecutar en laboratorio.

### 10.3 Alertas, umbrales e historial (Sprint 4)

- **Cloud Functions** (`functions/`, Node 20 + TypeScript): trigger
  `onValueUpdated` sobre `/devices/{deviceId}/state` que evalúa los umbrales de
  `foodLevel`/`waterLevel`, aplica **cooldown** por `(deviceId + tipo)`
  persistido en `/alerts/cooldown` y envía **FCM** (US-903) + **email**
  (nodemailer, US-904); registra eventos `low_food`/`low_water` en el historial.
  Guía de despliegue y SMTP: [`functions/README.md`](./functions/README.md).
- **Umbrales configurables** (US-604): pantalla en *Ajustes → Umbrales de
  alerta* para comida %, agua % y cooldown; se guardan en
  `/devices/{deviceId}/config/thresholds`.
- **Reglas RTDB** (US-906): aislamiento por usuario/dispositivo.
  Ver [`docs/reglas-rtdb.md`](./docs/reglas-rtdb.md).
- **Historial** (US-502/US-503/US-505): filtro por **mes/año** y por **tipo**
  (Dispensaciones / Alertas / Errores), con retención mínima de 1 mes.
- **Validación E2E** (Épico 11): plan de pruebas en
  [`docs/validacion.md`](./docs/validacion.md).

> ⚠️ El **despliegue real** de Functions/Rules y el envío efectivo de FCM/email
> requieren un proyecto Firebase y credenciales SMTP; hasta entonces se marcan
> como **pendientes de entorno real**.

> Los sprints cerrados y sus retrospectivas se documentan en
> [docs/sprints/](./docs/sprints/).

## 11. Getting Started

### Prerrequisitos

- [Flutter SDK](https://docs.flutter.dev/get-started/install) (versión estable recomendada)
- [Android Studio](https://developer.android.com/studio) / [VS Code](https://code.visualstudio.com/)
- Cuenta de [Google](https://accounts.google.com/) y acceso a [Firebase Console](https://console.firebase.google.com/)
- [Git](https://git-scm.com/) y [GitHub CLI (`gh`)](https://cli.github.com/)

### Pasos para ejecutar el proyecto

```bash
# 1. Clonar el repositorio
git clone https://github.com/bvillegasa-bit/pet-iot-feeder.git
cd pet-iot-feeder

# 2. Instalar dependencias de Flutter
flutter pub get

# 3. Crear/configurar proyecto Firebase (ver docs/setup-firebase.md)
# Descargar google-services.json y colocarlo en android/app/

# 4. Configurar FlutterFire
dart pub global activate flutterfire_cli
flutterfire configure

# 5. Ejecutar en dispositivo/emulador Android
flutter run
```

### Abrir en Android Studio (celular fisico)

1. **File > Open...** y selecciona la carpeta `pet-iot-feeder` (la raiz, NO `android/`).
2. Espera a que Gradle sincronice y se ejecute `flutter pub get` automaticamente.
3. En el celular: **Ajustes > Acerca del telefono > toca "Numero de compilacion" 7 veces** para activar Opciones de desarrollador; luego **Opciones de desarrollador > Depuracion por USB > ON**.
4. Conecta el celular por USB y acepta el aviso "¿Permitir depuracion por USB?".
5. Verifica con `flutter devices` que el dispositivo aparece.
6. Selecciona el dispositivo en la barra superior de Android Studio y pulsa **Run** (▲) o ejecuta `flutter run`.
7. La app arranca en **Modo Demo** (datos simulados) hasta que configures Firebase con `flutterfire configure` (ver `docs/setup-firebase.md`).

> **Nota (Windows):** como la ruta del proyecto contiene caracteres no-ASCII
> ("GESTION DE IOT" con tilde), se agrego `android.overridePathCheck=true` en
> `android/gradle.properties`. Si mueves el repo a una ruta sin tildes puedes
> eliminar esa linea. Tambien se habilito *core library desugaring*
> (requerido por `flutter_local_notifications`).

### Comandos utiles

```bash
flutter analyze          # Analisis estatico (sin errores esperados)
flutter test             # Tests unitarios de tema/utilidades
flutter build apk --debug   # Compila APK de depuracion
flutter build apk --release # APK de release (firmar antes de publicar)
```

## 12. Equipo de Desarrollo

**Proyecto Académico - Gestión de IoT | UCV FIA 2026**

| Apellidos y Nombres | Rol |
|---|---|
| **Armas Morante, Deyvi Smith** | Desarrollador |
| **Chang Cotrina, Pedro Daniel** | Desarrollador |
| **Carbajal Ocmin, John Antonio** | Desarrollador |
| **Quispe Venega, Fernando Daniel** | Desarrollador |
| **Ramos Condori, Jose Fernando** | Desarrollador |
| **Romero Soto, Rodrigo Alfonso** | Desarrollador |
| **Salas Ampuero, Cielo Almendra** | Desarrollador |
| **Soto Guadiamus Jairo Giordano Luliano** | Desarrollador |
| **Villegas Arceles, Bernabé Alberto** | Desarrollador |

**Asesor**: Mgtr. Lucero Carrillo, Erick David

**Universidad**: Universidad César Vallejo (UCV) – Facultad de Ingeniería y Arquitectura (FIA)  
**Ciclo Académico**: VIII Ciclo – Gestión de IoT  
**Año**: 2026

## 13. Licencia

Proyecto académico con fines educativos. Repositorio privado.
