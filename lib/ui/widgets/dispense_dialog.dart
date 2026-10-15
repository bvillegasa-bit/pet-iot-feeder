import 'package:flutter/material.dart';

import '../../core/constants/app_config.dart';
import '../../core/constants/app_strings.dart';
import '../../core/utils/dispense_helper.dart';

/// Diálogo para elegir la cantidad a dispensar (US-301/302).
///
/// Devuelve la cantidad seleccionada en gramos/mililitros, o `null` si el
/// usuario cancela. Es UI pura: el ViewModel decide qué hacer con el valor.
Future<int?> showDispenseQuantityDialog(
  BuildContext context, {
  required bool isFood,
  int initialAmount = AppConfig.defaultDispenseAmount,
}) {
  int amount = DispenseHelper.clampAmount(initialAmount);

  return showDialog<int>(
    context: context,
    builder: (BuildContext ctx) {
      return StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setState) {
          final ThemeData theme = Theme.of(ctx);
          final String unit = isFood ? 'g' : 'ml';
          return AlertDialog(
            title: Row(
              children: <Widget>[
                Icon(isFood ? Icons.fastfood : Icons.water_drop,
                    color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(isFood
                    ? 'Dispensar comida'
                    : 'Dispensar agua'),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  AppStrings.dispenseQuantityTitle,
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                Text(
                  '$amount $unit',
                  style: theme.textTheme.displaySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                ),
                Slider(
                  value: amount.toDouble(),
                  min: AppConfig.minDispenseAmount.toDouble(),
                  max: AppConfig.maxDispenseAmount.toDouble(),
                  divisions: (AppConfig.maxDispenseAmount -
                          AppConfig.minDispenseAmount) ~/
                      AppConfig.dispenseStep,
                  label: '$amount $unit',
                  onChanged: (double value) =>
                      setState(() => amount = value.round()),
                ),
                Wrap(
                  spacing: 8,
                  children: <int>[20, 50, 100, 150, 200].map((int preset) {
                    return ActionChip(
                      label: Text('$preset $unit'),
                      onPressed: () => setState(() => amount = preset),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
                Text(
                  isFood
                      ? '≈ ${DispenseHelper.foodPortions(amount)} porción(es) '
                          'de ${AppConfig.foodPortionG} g.'
                      : '≈ ${DispenseHelper.waterPortions(amount)} porción(es) '
                          'de ${AppConfig.mlPerPortion} ml.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.outline,
                  ),
                ),
              ],
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text(AppStrings.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, amount),
                child: const Text('Continuar'),
              ),
            ],
          );
        },
      );
    },
  );
}

/// Diálogo de confirmación previa (US-303): "¿Seguro?".
///
/// Devuelve true si el usuario confirma, false/null en caso contrario.
Future<bool?> showDispenseConfirmDialog(
  BuildContext context, {
  required bool isFood,
  required int amount,
}) {
  final String unit = isFood ? 'g' : 'ml';
  return showDialog<bool>(
    context: context,
    builder: (BuildContext ctx) => AlertDialog(
      title: const Text(AppStrings.dispenseConfirmTitle),
      content: Text(
        '¿Seguro que deseas dispensar $amount $unit de '
        '${isFood ? 'comida' : 'agua'} ahora?',
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text(AppStrings.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text(AppStrings.confirm),
        ),
      ],
    ),
  );
}
