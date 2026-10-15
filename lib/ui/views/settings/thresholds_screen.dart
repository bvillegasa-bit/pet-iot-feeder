import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../data/models/device_thresholds.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/thresholds_viewmodel.dart';
import '../../widgets/empty_state.dart';

/// Pantalla de configuración de umbrales de alerta por dispositivo (US-604).
///
/// - Umbral de comida (%) y agua (%) antes de disparar la alerta.
/// - Cooldown (min) entre reenvíos de la misma alerta (US-605).
class ThresholdsScreen extends StatefulWidget {
  const ThresholdsScreen({super.key});

  @override
  State<ThresholdsScreen> createState() => _ThresholdsScreenState();
}

class _ThresholdsScreenState extends State<ThresholdsScreen> {
  bool _noDevice = false;
  bool _initialized = false;

  double _food = DeviceThresholds.defaultFood.toDouble();
  double _water = DeviceThresholds.defaultWater.toDouble();
  double _cooldown = DeviceThresholds.defaultCooldownMinutes.toDouble();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final String? deviceId = context.read<AuthViewModel>().primaryDeviceId;
      if (deviceId == null) {
        setState(() => _noDevice = true);
      } else {
        context.read<ThresholdsViewModel>().start(deviceId);
      }
    });
  }

  /// Sincroniza los sliders con los valores remotos solo la primera vez,
  /// para no sobrescribir lo que el usuario está editando.
  void _syncFromRemote(DeviceThresholds t) {
    _food = t.food.toDouble();
    _water = t.water.toDouble();
    _cooldown = t.cooldownMinutes.toDouble();
    _initialized = true;
  }

  @override
  Widget build(BuildContext context) {
    final ThresholdsViewModel vm = context.watch<ThresholdsViewModel>();
    final ThemeData theme = Theme.of(context);

    if (_noDevice) {
      return const EmptyState(
        icon: Icons.devices_outlined,
        message: 'Vincula un dispositivo para configurar sus umbrales.',
      );
    }

    if (vm.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    // Refleja los valores remotos la primera vez que llegan.
    if (!_initialized) {
      _syncFromRemote(vm.thresholds);
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Text(
          'Umbrales de alerta',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          'Las Cloud Functions envían un push (FCM) y un email cuando el '
          'nivel cae por debajo de estos valores.',
          style: theme.textTheme.bodySmall
              ?.copyWith(color: theme.colorScheme.outline),
        ),
        const SizedBox(height: 16),

        // --- Nivel de comida ------------------------------------------------
        _ThresholdCard(
          icon: Icons.restaurant,
          color: AppColors.eventDispense,
          title: 'Comida',
          valueLabel: '${_food.toInt()}%',
          slider: Slider(
            value: _food,
            min: DeviceThresholds.minLevel.toDouble(),
            max: DeviceThresholds.maxLevel.toDouble(),
            divisions:
                DeviceThresholds.maxLevel - DeviceThresholds.minLevel,
            label: '${_food.toInt()}%',
            onChanged: vm.isSaving
                ? null
                : (double v) => setState(() => _food = v),
          ),
        ),
        const SizedBox(height: 12),

        // --- Nivel de agua --------------------------------------------------
        _ThresholdCard(
          icon: Icons.water_drop,
          color: AppColors.eventDispense,
          title: 'Agua',
          valueLabel: '${_water.toInt()}%',
          slider: Slider(
            value: _water,
            min: DeviceThresholds.minLevel.toDouble(),
            max: DeviceThresholds.maxLevel.toDouble(),
            divisions:
                DeviceThresholds.maxLevel - DeviceThresholds.minLevel,
            label: '${_water.toInt()}%',
            onChanged: vm.isSaving
                ? null
                : (double v) => setState(() => _water = v),
          ),
        ),
        const SizedBox(height: 12),

        // --- Cooldown -------------------------------------------------------
        _ThresholdCard(
          icon: Icons.timer_outlined,
          color: AppColors.levelWarning,
          title: 'Cooldown entre alertas',
          valueLabel: '${_cooldown.toInt()} min',
          slider: Slider(
            value: _cooldown,
            min: DeviceThresholds.minCooldown.toDouble(),
            max: DeviceThresholds.maxCooldown.toDouble(),
            divisions:
                (DeviceThresholds.maxCooldown - DeviceThresholds.minCooldown) ~/
                    DeviceThresholds.cooldownStep,
            label: '${_cooldown.toInt()} min',
            onChanged: vm.isSaving
                ? null
                : (double v) => setState(() => _cooldown = v),
          ),
        ),
        const SizedBox(height: 20),

        // --- Feedback -------------------------------------------------------
        if (vm.errorMessage != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              vm.errorMessage!,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.error),
            ),
          ),
        if (vm.feedback != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              vm.feedback!,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: AppColors.levelOk),
            ),
          ),

        FilledButton.icon(
          onPressed: vm.isSaving
              ? null
              : () => vm.save(
                    food: _food.toInt(),
                    water: _water.toInt(),
                    cooldownMinutes: _cooldown.toInt(),
                  ),
          icon: vm.isSaving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.save_outlined),
          label: Text(vm.isSaving ? 'Guardando…' : 'Guardar umbrales'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        ),
      ],
    );
  }
}

/// Tarjeta con un slider de umbral.
class _ThresholdCard extends StatelessWidget {
  const _ThresholdCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.valueLabel,
    required this.slider,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String valueLabel;
  final Widget slider;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(icon, color: color, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(title, style: theme.textTheme.titleSmall),
                ),
                Text(
                  valueLabel,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(color: color, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            slider,
          ],
        ),
      ),
    );
  }
}
