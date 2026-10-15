import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_strings.dart';
import '../../../data/models/feeding_schedule.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/schedule_viewmodel.dart';
import '../../widgets/empty_state.dart';

/// Lista de horarios programados (CRUD en RTDB; ejecución local en ESP32).
class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  ScheduleViewModel? _viewModel;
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
    final ScheduleViewModel vm = context.read<ScheduleViewModel>();
    if (_viewModel == null) {
      _viewModel = vm;
      vm.addListener(_onViewModelChanged);
    }
    vm.start(deviceId);
  }

  void _onViewModelChanged() {
    if (!mounted || _showingMessage) return;
    final ScheduleViewModel? vm = _viewModel;
    if (vm == null) return;
    final String? message = vm.successMessage ?? vm.errorMessage;
    if (message == null) return;
    _showingMessage = true;
    final bool isError = vm.successMessage == null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showingMessage = false;
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(message),
          backgroundColor: isError
              ? Theme.of(context).colorScheme.error
              : Colors.green,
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
    final ScheduleViewModel vm = context.watch<ScheduleViewModel>();

    if (_noDevice) {
      return const EmptyState(
        icon: Icons.devices_outlined,
        message: 'Vincula un dispositivo para programar horarios.',
      );
    }

    if (vm.isLoading && vm.schedules.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (vm.schedules.isEmpty) {
      return Scaffold(
        body: const EmptyState(
          icon: Icons.schedule_outlined,
          message: AppStrings.scheduleEmpty,
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => Navigator.pushNamed(context, AppRoutes.scheduleEdit),
          icon: const Icon(Icons.add),
          label: const Text('Nuevo horario'),
        ),
      );
    }

    final List<FeedingSchedule> active = vm.activeSchedules;
    final List<FeedingSchedule> inactive = vm.inactiveSchedules;

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
        children: <Widget>[
          // Banner de sincronización (US-404/405).
          _SyncBanner(pendingCount: vm.pendingCount),
          if (active.isNotEmpty) ...<Widget>[
            _SectionHeader(
              title: AppStrings.scheduleActive,
              count: active.length,
            ),
            ...active.map((FeedingSchedule s) => _ScheduleCard(
                  schedule: s,
                  isPending: vm.isPending(s.scheduleId),
                )),
          ],
          if (inactive.isNotEmpty) ...<Widget>[
            _SectionHeader(
              title: AppStrings.scheduleInactive,
              count: inactive.length,
            ),
            ...inactive.map((FeedingSchedule s) => _ScheduleCard(
                  schedule: s,
                  isPending: vm.isPending(s.scheduleId),
                )),
          ],
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.pushNamed(context, AppRoutes.scheduleEdit),
        icon: const Icon(Icons.add),
        label: const Text('Nuevo horario'),
      ),
    );
  }
}

class _SyncBanner extends StatelessWidget {
  const _SyncBanner({required this.pendingCount});

  final int pendingCount;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool synced = pendingCount == 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: <Widget>[
          Icon(
            synced ? Icons.cloud_done_outlined : Icons.cloud_sync_outlined,
            size: 18,
            color: synced ? Colors.green : theme.colorScheme.tertiary,
          ),
          const SizedBox(width: 8),
          Text(
            synced
                ? AppStrings.scheduleSynced
                : '$pendingCount ${AppStrings.scheduleSyncPending}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: synced ? Colors.green : theme.colorScheme.tertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: Text(
        '$title ($count)',
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({required this.schedule, required this.isPending});

  final FeedingSchedule schedule;
  final bool isPending;

  @override
  Widget build(BuildContext context) {
    final ScheduleViewModel vm = context.watch<ScheduleViewModel>();
    final ThemeData theme = Theme.of(context);

    return Card(
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Icon(
          Icons.schedule,
          color: schedule.enabled
              ? theme.colorScheme.primary
              : theme.colorScheme.outline,
        ),
        title: Row(
          children: <Widget>[
            Text(
              schedule.time,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: schedule.enabled
                    ? null
                    : theme.colorScheme.outline,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              schedule.daysLabel,
              style: theme.textTheme.labelLarge
                  ?.copyWith(color: theme.colorScheme.outline),
            ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              '${schedule.targetLabel} · ${schedule.foodAmountG} g · '
              '${schedule.waterAmountMl} ml',
            ),
            if (isPending) ...<Widget>[
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(Icons.cloud_upload_outlined,
                      size: 14, color: theme.colorScheme.tertiary),
                  const SizedBox(width: 4),
                  Text(
                    AppStrings.scheduleSyncPending,
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: theme.colorScheme.tertiary),
                  ),
                ],
              ),
            ],
          ],
        ),
        trailing: Switch(
          value: schedule.enabled,
          onChanged: (_) => vm.toggle(schedule),
        ),
        onTap: () => Navigator.pushNamed(
          context,
          AppRoutes.scheduleEdit,
          arguments: schedule,
        ),
      ),
    );
  }
}
