#pragma once

// ============================================================================
//  secrets.example.h - PLANTILLA de credenciales (NO contiene secretos reales)
// ----------------------------------------------------------------------------
//  INSTRUCCIONES:
//    1. Copia este archivo como "secrets.h" en la MISMA carpeta.
//    2. Rellena los valores con tus credenciales reales.
//    3. "secrets.h" está en .gitignore: NUNCA lo subas al repositorio.
//
//      PowerShell:  Copy-Item secrets.example.h secrets.h
//      Bash:        cp secrets.example.h secrets.h
// ============================================================================

// ------------------------------- Device ID ----------------------------------
// DEVICE_ID se define en config.h como fuente única de verdad
// ("pet-feeder-01" por defecto). NO lo dupliques aquí salvo que necesites un
// override; en ese caso usa exactamente el mismo valor que registra la app.
// #define DEVICE_ID   "pet-feeder-01"

// ----------------------------- Wi-Fi 2.4 GHz --------------------------------
// IMPORTANTE: el ESP32 solo conecta a redes de 2.4 GHz. No uses una SSID de
// 5 GHz ni una red con aislamiento de clientes (el broker debe ser alcanzable).
#define WIFI_SSID       "TU_SSID_WIFI"
#define WIFI_PASSWORD   "TU_PASSWORD_WIFI"

// ------------------------------- Broker MQTT ---------------------------------
// Debe coincidir con el broker de la app Flutter
// (lib/core/constants/app_config.dart -> mqttHost/mqttPort).
// broker.emqx.io es público: normalmente no requiere usuario/password.
// Si usas un broker privado, coloca aquí sus credenciales reales.
#define MQTT_HOST       "broker.emqx.io"
#define MQTT_PORT       1883
#define MQTT_USER       ""      // vacío para broker.emqx.io público
#define MQTT_PASSWORD   ""      // vacío para broker.emqx.io público

// ------------------------------ Firebase RTDB --------------------------------
// API key Web del proyecto + URL de la Realtime Database.
#define FIREBASE_API_KEY        "TU_FIREBASE_API_KEY"
#define FIREBASE_DATABASE_URL   "https://tu-proyecto-default-rtdb.firebaseio.com"

// Usuario de servicio (email/password) creado en Firebase Auth para el ESP32.
#define FIREBASE_USER_EMAIL     "device@tu-proyecto.com"
#define FIREBASE_USER_PASSWORD  "password_del_usuario_esp32"
