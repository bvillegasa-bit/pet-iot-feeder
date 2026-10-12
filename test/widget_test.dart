import 'package:flutter_test/flutter_test.dart';
import 'package:pet_iot_feeder/core/constants/app_colors.dart';
import 'package:pet_iot_feeder/core/theme/app_theme.dart';
import 'package:pet_iot_feeder/core/utils/status_helper.dart';

void main() {
  test('Tema Material 3 claro y oscuro se generan correctamente', () {
    expect(AppTheme.light.useMaterial3, true);
    expect(AppTheme.dark.useMaterial3, true);
    expect(
      AppTheme.light.colorScheme.primary,
      AppColors.seed,
    );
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
