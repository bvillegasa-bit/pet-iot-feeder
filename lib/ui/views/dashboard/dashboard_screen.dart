import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/utils/status_helper.dart';
import '../../../data/models/device.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/dashboard_viewmodel.dart';
import '../../widgets/dispense_button.dart';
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  void _start() {
    if (!mounted) return;
    final AuthViewModel auth = context.read<AuthViewModel>();
    final String? deviceId = auth.primaryDeviceId;
    if (deviceId == null) {
      setState(() => _noDevice = true);
      return;
    }
    final DashboardViewModel vm = context.read<DashboardViewModel>();
    if (_viewModel == null) {
      _viewModel = vm;
      vm.addListener(_onViewModelChanged);
    }
    vm.start(deviceId);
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

  @override
  void dispose() {
    _viewModel?.removeListener(_onViewModelChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final DashboardViewModel vm = context.watch<DashboardViewModel>();
    final ThemeData theme = Theme.of(context);

    if (_noDevice) {
      return const EmptyState(
        icon: Icons.devices_outlined,
        message:
            'Aún no tienes un dispositivo vinculado.\n'
            'Vincula tu PET Feeder para ver sus niveles (US-103).',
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
          // --- Estado de conexión ------------------------------------------
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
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
                          device.online
                              ? 'En línea · ${StatusHelper.statusLabel(device.status)}'
                              : 'Desconectado',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: device.online
                                ? AppColors.online
                                : AppColors.offline,
                          ),
                        ),
                        Text(
                          'Última actividad: '
                          '${StatusHelper.relativeTime(device.lastSeen)}',
                          style: theme.textTheme.bodySmall,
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
            ),
          ),
          const SizedBox(height: 12),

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
                  isLoading: vm.isDispensing,
                  onPressed: () => vm.dispenseFood(),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DispenseButton(
                  label: AppStrings.dispenseWater,
                  icon: Icons.water_drop,
                  isLoading: vm.isDispensing,
                  onPressed: () => vm.dispenseWater(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Los comandos se envían por MQTT a petiot/v1/${device.deviceId}/cmd',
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
