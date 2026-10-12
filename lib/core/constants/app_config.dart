/// Parámetros globales de configuración de la app.
///
/// [isDemo] se define en `main.dart` al iniciar: si Firebase NO puede
/// inicializarse (falta `google-services.json` / `flutterfire configure`),
/// la app entra en **modo demo** con datos simulados para poder probarse.
class AppConfig {
  AppConfig._();

  /// true => Firebase no inicializó; se usan datos y servicios simulados.
  static bool isDemo = false;

  /// Identificador del dispositivo usado en modo demo.
  static const String demoDeviceId = 'demo-device-01';

  /// Umbral de nivel bajo (%) para alertas visuales.
  static const int lowLevelThreshold = 15;

  /// Umbral de nivel medio (%) para indicador naranja.
  static const int warningLevelThreshold = 40;

  // -------------------------------------------------------------------------
  // Datos del broker MQTT (reemplazar tras montar el broker de pruebas).
  // TODO: mover a un archivo de configuración/entorno y NO commitear credenciales
  //       en producción.
  // -------------------------------------------------------------------------
  static const String mqttHost = 'broker.emqx.io'; // broker público de pruebas
  static const int mqttPort = 1883; // 8883 para TLS
  static const String? mqttUsername = null; // TODO: reemplazar tras definir broker
  static const String? mqttPassword = null; // TODO: reemplazar tras definir broker

  /// ID de dispositivo por defecto usado si el usuario aún no vincula uno.
  static const String defaultDeviceId = 'pet-feeder-01';
}
