/// Excepción de dominio con mensaje listo para mostrar al usuario (español).
class AppException implements Exception {
  const AppException(this.message);

  final String message;

  @override
  String toString() => message;
}
