#pragma once

// ============================================================================
//  wifi_helper.h - Conexión Wi-Fi con reconexión NO bloqueante
// ----------------------------------------------------------------------------
//  Se encarga de:
//    - Iniciar la conexión en modo estación (STA).
//    - Reintentar la conexión de forma periódica SIN bloquear loop().
//    - Exponer IP local y RSSI para la telemetría/estado.
// ============================================================================

#include <Arduino.h>

namespace WifiHelper {

// Inicia el subsistema Wi-Fi (no bloquea; la conexión ocurre luego).
void begin();

// Debe llamarse con frecuencia desde loop(): supervisa el estado, imprime
// transiciones y reintenta sin bloquear ni romper la asociación en curso.
void ensureConnected();

// Alias de compatibilidad: equivale a ensureConnected().
void loop();

// Indica si el ESP32 está asociado y con IP válida.
bool isConnected();

// IP local asignada como texto (vacío si aún no conecta).
String localIP();

// Intensidad de señal en dBm.
int32_t rssi();

}  // namespace WifiHelper
