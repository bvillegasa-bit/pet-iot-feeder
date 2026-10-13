import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pet_iot_feeder/core/constants/app_colors.dart';
import 'package:pet_iot_feeder/core/theme/app_theme.dart';
import 'package:pet_iot_feeder/core/utils/status_helper.dart';

void main() {
  // Inicializa el binding para que google_fonts no falle en el entorno de test.
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Tema Material 3 claro y oscuro se generan correctamente', () {
    expect(AppTheme.light.useMaterial3, true);
    expect(AppTheme.dark.useMaterial3, true);
    // ColorScheme.fromSeed NO devuelve el seed como primary, por eso se
    // verifica el brillo del esquema derivado, no la igualdad con el seed.
    expect(AppTheme.light.colorScheme.brightness, Brightness.light);
    expect(AppTheme.dark.colorScheme.brightness, Brightness.dark);
    // El color semilla del proyecto es el teal definido en AppColors.
    expect(AppColors.seed, const Color(0xFF00695C));
  });

  test('StatusHelper.calculate percentages and colors', () {
    expect(StatusHelper.percentage(50, 100), 50);
    expect(StatusHelper.percentage(0, 100), 0);
    expect(StatusHelper.percentage(250, 100), 100); // tope en 100
    expect(StatusHelper.percentage(10, 0), 0); // evita división por cero
    expect(
      StatusHelper.levelColor(10),
      AppColors.levelLow,
    );
    expect(
      StatusHelper.levelColor(30),
      AppColors.levelWarning,
    );
    expect(
      StatusHelper.levelColor(80),
      AppColors.levelOk,
    );
  });
}
