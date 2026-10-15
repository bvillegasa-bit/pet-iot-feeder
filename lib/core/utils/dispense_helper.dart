import '../constants/app_config.dart';

/// Utilidades puras para la dispensación manual (US-301/302).
///
/// Traduce las cantidades configurables por el usuario (gramos / mililitros)
/// al número de "porciones" que entiende el firmware (`config.h`):
///   - Comida: `FOOD_PORTION_G = 50 g` por porción.
///   - Agua:   `PUMP_ML_PER_PORTION = 50 ml` por porción.
///
/// El mapeo se documenta para mantener el contrato app ↔ firmware.
class DispenseHelper {
  DispenseHelper._();

  /// Gramos por porción de comida (espejo de FOOD_PORTION_G).
  static int get gramsPerPortion => AppConfig.foodPortionG;

  /// Mililitros por porción de agua (espejo de PUMP_ML_PER_PORTION).
  static int get mlPerPortion => AppConfig.mlPerPortion;

  /// Convierte gramos a porciones (mínimo 1). Redondeo al entero más cercano.
  static int foodPortions(int grams) {
    if (grams <= 0) return 1;
    final int portions = (grams / gramsPerPortion).round();
    return portions < 1 ? 1 : portions;
  }

  /// Convierte mililitros a porciones (mínimo 1).
  static int waterPortions(int ml) {
    if (ml <= 0) return 1;
    final int portions = (ml / mlPerPortion).round();
    return portions < 1 ? 1 : portions;
  }

  /// Normaliza una cantidad al rango permitido por la UI.
  static int clampAmount(int amount) =>
      amount.clamp(AppConfig.minDispenseAmount, AppConfig.maxDispenseAmount);

  /// Etiqueta legible ("150 g" / "120 ml").
  static String amountLabel({required bool isFood, required int amount}) =>
      isFood ? '$amount g' : '$amount ml';
}
