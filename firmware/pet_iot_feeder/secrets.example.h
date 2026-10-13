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

// ----------------------------- Wi-Fi 2.4 GHz --------------------------------
#define WIFI_SSID       "TU_SSID_WIFI"
#define WIFI_PASSWORD   "TU_PASSWORD_WIFI"

// ------------------------------- Broker MQTT ---------------------------------
// Ej.: EMQX Cloud / HiveMQ / broker local (Mosquitto)
#define MQTT_HOST       "broker.example.com"
#define MQTT_PORT       1883
#define MQTT_USER       "usuario_mqtt"
#define MQTT_PASSWORD   "password_mqtt"

// ------------------------------ Firebase RTDB --------------------------------
// API key Web del proyecto + URL de la Realtime Database.
#define FIREBASE_API_KEY        "TU_FIREBASE_API_KEY"
#define FIREBASE_DATABASE_URL   "https://tu-proyecto-default-rtdb.firebaseio.com"

// Usuario de servicio (email/password) creado en Firebase Auth para el ESP32.
#define FIREBASE_USER_EMAIL     "device@tu-proyecto.com"
#define FIREBASE_USER_PASSWORD  "password_del_usuario_esp32"
