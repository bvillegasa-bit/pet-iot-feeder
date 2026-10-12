/// Cadenas de texto compartidas de la app (español).
class AppStrings {
  AppStrings._();

  static const String appName = 'PET-IoT Feeder';
  static const String appTagline = 'Alimentación inteligente para tu mascota';

  // Modo demostración (Firebase no configurado).
  static const String demoBanner =
      'Modo demo — configura Firebase (flutterfire configure)';
  static const String demoUserEmail = 'demo@petiot.pe';
  static const String demoUserName = 'Usuario Demo';

  // Mensajes generales.
  static const String genericError =
      'Ocurrió un error inesperado. Inténtalo de nuevo.';
  static const String connectionError =
      'Sin conexión con el servidor. Verifica tu red.';
  static const String requiredField = 'Este campo es obligatorio.';
  static const String invalidEmail = 'Ingresa un correo válido.';
  static const String shortPassword = 'La contraseña debe tener al menos 6 caracteres.';

  // Autenticación.
  static const String loginTitle = 'Iniciar sesión';
  static const String registerTitle = 'Crear cuenta';
  static const String logoutConfirmTitle = 'Cerrar sesión';
  static const String logoutConfirmBody =
      '¿Deseas cerrar sesión en este dispositivo?';

  // Dispensación.
  static const String dispenseFood = 'Dispensar comida';
  static const String dispenseWater = 'Dispensar agua';
  static const String dispenseSuccess = 'Comando enviado al dispensador.';
  static const String dispenseDemoOk =
      'Dispensación simulada (modo demo).';

  // Horarios.
  static const String scheduleEmpty =
      'No hay horarios programados. Crea el primero.';
  static const String scheduleSaved = 'Horario guardado.';
  static const String scheduleDeleted = 'Horario eliminado.';

  // Historial.
  static const String historyEmpty =
      'No hay eventos registrados en este mes.';
}
