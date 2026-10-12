import 'package:flutter/material.dart';

/// Paleta de colores del proyecto PET-IoT Feeder.
/// Material 3 con semilla `teal` (consistente con tema de la app).
class AppColors {
  AppColors._();

  /// Color semilla usado para derivar el ColorScheme de Material 3.
  static const Color seed = Color(0xFF00695C);

  /// Niveles (barras de progreso de comida/agua).
  static const Color levelOk = Color(0xFF43A047); // verde: nivel sano
  static const Color levelWarning = Color(0xFFFB8C00); // naranja: nivel medio
  static const Color levelLow = Color(0xFFE53935); // rojo: nivel bajo

  /// Estados de conexión del dispositivo.
  static const Color online = Color(0xFF43A047);
  static const Color offline = Color(0xFF9E9E9E);
  static const Color error = Color(0xFFE53935);

  /// Banner de modo demostración (sin Firebase configurado).
  static const Color demoBanner = Color(0xFFFFB300);
  static const Color onDemoBanner = Color(0xFF3E2723);

  /// Colores de tipo de evento del historial.
  static const Color eventDispense = Color(0xFF1E88E5);
  static const Color eventManual = Color(0xFF8E24AA);
  static const Color eventAlert = Color(0xFFE53935);
  static const Color eventSystem = Color(0xFF546E7A);
}
