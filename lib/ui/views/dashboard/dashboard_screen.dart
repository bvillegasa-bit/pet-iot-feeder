import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_config.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/utils/status_helper.dart';
import '../../../data/models/device.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/dashboard_viewmodel.dart';
import '../../widgets/dispense_button.dart';
import '../../widgets/dispense_dialog.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/level_indicator_card.dart';

/// Dashboard: niveles de comida/agua en tiempo real (stream RTDB),
/// estado de conexión y dispensación manual (MQTT).
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  DashboardViewModel? _viewModel;
  bool _noDevice = false;
  bool _showingMessage = false;
  final TextEditingController _deviceIdController = TextEditingController(
    text: AppConfig.defaultDeviceId,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  void _start() {
    if (!mounted) return;
    final AuthViewModel auth = context.read<AuthViewModel>();
    final String? deviceId = auth.primaryDeviceId;
    if (deviceId == null || deviceId.isEmpty) {
      setState(() => _noDevice = true);
      return;
    }
    setState(() => _noDevice = false);
    final DashboardViewModel vm = context.read<DashboardViewModel>();
    if (_viewModel == null) {
      _viewModel = vm;
      vm.addListener(_onViewModelChanged);
    }
    vm.start(deviceId);
  }

  Future<void> _linkDevice() async {
    final String deviceId = _deviceIdController.text.trim();
    if (deviceId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ingresa el ID del dispositivo')),
      );
      return;
    }
    final AuthViewModel auth = context.read<AuthViewModel>();
    final bool ok = await auth.linkDevice(deviceId);
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dispositivo vinculado correctamente')),
      );
      _start();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(auth.errorMessage ?? 'No se pudo vincular el dispositivo'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  void _onViewModelChanged() {
    if (!mounted || _showingMessage) return;
    final DashboardViewModel? vm = _viewModel;
    if (vm == null) return;
    final String? message = vm.feedback ?? vm.errorMessage;
    if (message == null) return;
    _showingMessage = true;
    final bool isError = vm.feedback == null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showingMessage = false;
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(message),
          backgroundColor: isError
              ? Theme.of(context).colorScheme.error
              : AppColors.levelOk,
        ));
      vm.clearMessages();
    });
  }

  /// Flujo US-301/302/303: cantidad configurable → confirmación → comando.
  Future<void> _openDispense({required bool isFood}) async {
    final DashboardViewModel? vm = _viewModel;
    if (vm == null || vm.isBusy) return;

    final int? amount = await showDispenseQuantityDialog(
      context,
      isFood: isFood,
    );
    if (amount == null || !mounted) return;

    final bool? confirm = await showDispenseConfirmDialog(
      context,
      isFood: isFood,
      amount: amount,
    );
    if (confirm != true || !mounted) return;

    if (isFood) {
      await vm.dispenseFood(grams: amount);
    } else {
      await vm.dispenseWater(ml: amount);
    }
  }

  @override
  void dispose() {
    _viewModel?.removeListener(_onViewModelChanged);
    _deviceIdController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final DashboardViewModel vm = context.watch<DashboardViewModel>();
    final AuthViewModel auth = context.watch<AuthViewModel>();
    final ThemeData theme = Theme.of(context);

    if (_noDevice) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Icon(Icons.devices_outlined,
                  size: 72, color: theme.colorScheme.outline),
              const SizedBox(height: 16),
              Text(
                'Aún no tienes un dispositivo vinculado',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                'Ingresa el ID del ESP32 que configuraste en secrets.h\n(ej. pet-feeder-01)',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.outline),
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _deviceIdController,
                decoration: const InputDecoration(
                  labelText: 'Device ID',
                  prefixIcon: Icon(Icons.router_outlined),
                  hintText: 'pet-feeder-01',
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: auth.isBusy ? null : _linkDevice,
                icon: auth.isBusy
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.link),
                label: Text(auth.isBusy ? 'Vinculando...' : 'Vincular dispositivo'),
              ),
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: () => _start(),
                icon: const Icon(Icons.refresh),
                label: const Text('Volver a comprobar'),
              ),
            ],
          ),
        ),
      );
    }

    if (vm.isLoading && vm.device == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final Device? device = vm.device;
    if (device == null) {
      return EmptyState(
        icon: Icons.cloud_off_outlined,
        message: vm.errorMessage ??
            'Sin datos del dispositivo. Revisa la conexión.',
        action: TextButton.icon(
          onPressed: _start,
          icon: const Icon(Icons.refresh),
          label: const Text('Reintentar'),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () async => _start(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          // --- Estado de conexión y del dispositivo (US-203/204) -----------
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        device.online ? Icons.wifi : Icons.wifi_off,
                        color: device.online
                            ? AppColors.online
                            : AppColors.offline,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(device.name,
                                style: theme.textTheme.titleMedium),
                            Text(
                              device.online ? 'En línea' : 'Desconectado',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: device.online
                                    ? AppColors.online
                                    : AppColors.offline,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: <Widget>[
                          Text(
                            vm.mqttConnected ? 'MQTT ON' : 'MQTT OFF',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: vm.mqttConnected
                                  ? AppColors.online
                                  : AppColors.offline,
                            ),
                          ),
                          Text('v${device.fw}',
                              style: theme.textTheme.labelSmall),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Estado del dispositivo (idle/dispensing/error/low).
                  Row(
                    children: <Widget>[
                      Icon(
                        StatusHelper.statusIcon(device.status),
                        size: 20,
                        color: StatusHelper.statusColor(device.status),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          StatusHelper.statusDescription(device.status),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: StatusHelper.statusColor(device.status),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: <Widget>[
                      Icon(Icons.schedule,
                          size: 16, color: theme.colorScheme.outline),
                      const SizedBox(width: 8),
                      Text(
                        'Última actividad: '
                        '${StatusHelper.formatTimestamp(device.lastSeen)} '
                        '(${StatusHelper.relativeTime(device.lastSeen)})',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // --- Feedback en tiempo real de dispensación (US-304) ------------
          if (vm.isDeviceDispensing) ...<Widget>[
            Card(
              color: StatusHelper.statusColor('dispensing').withValues(
                    alpha: 0.12,
                  ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: <Widget>[
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      AppStrings.dispensingNow,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: StatusHelper.statusColor('dispensing'),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],

          // --- Niveles ------------------------------------------------------
          LevelIndicatorCard(
            title: 'Comida',
            icon: Icons.fastfood,
            percent: device.foodLevel,
            subtitle: '${device.foodWeightG} g restantes',
          ),
          const SizedBox(height: 12),
          LevelIndicatorCard(
            title: 'Agua',
            icon: Icons.water_drop_outlined,
            percent: device.waterLevel,
            subtitle: 'Nivel ${device.waterDistCm} cm',
          ),
          const SizedBox(height: 20),

          // --- Dispensación manual -----------------------------------------
          Text('Dispensación manual', style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: DispenseButton(
                  label: AppStrings.dispenseFood,
                  icon: Icons.fastfood,
                  isLoading: vm.isBusy,
                  onPressed: () => _openDispense(isFood: true),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DispenseButton(
                  label: AppStrings.dispenseWater,
                  icon: Icons.water_drop,
                  isLoading: vm.isBusy,
                  onPressed: () => _openDispense(isFood: false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Los comandos se envían por MQTT (QoS 1) a '
            'petiot/v1/${device.deviceId}/cmd en gramos (comida) o '
            'mililitros (agua).',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.outline),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
