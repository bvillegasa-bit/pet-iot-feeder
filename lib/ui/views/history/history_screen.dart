import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../data/repositories/history_repository.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/history_viewmodel.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/event_list_tile.dart';

/// Historial de actividades con filtro mensual y gráfica diaria.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  bool _noDevice = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final String? deviceId =
          context.read<AuthViewModel>().primaryDeviceId;
      if (deviceId == null) {
        setState(() => _noDevice = true);
      } else {
        context.read<HistoryViewModel>().start(deviceId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final HistoryViewModel vm = context.watch<HistoryViewModel>();
    final ThemeData theme = Theme.of(context);

    if (_noDevice) {
      return const EmptyState(
        icon: Icons.devices_outlined,
        message: 'Vincula un dispositivo para ver el historial.',
      );
    }

    if (vm.isLoading && vm.allEvents.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (vm.errorMessage != null && vm.allEvents.isEmpty) {
      return EmptyState(
        icon: Icons.cloud_off_outlined,
        message: vm.errorMessage!,
      );
    }

    if (vm.allEvents.isEmpty) {
      return const EmptyState(
        icon: Icons.history_outlined,
        message: AppStrings.historyEmpty,
      );
    }

    final List<DateTime> months = vm.availableMonths;
    final Map<int, int> perDay = vm.eventsPerDay;
    final int maxCount = perDay.values.fold<int>(0, (int a, int b) => a > b ? a : b);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: <Widget>[
        // --- Selector de mes ----------------------------------------------
        Card(
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: <Widget>[
                const Icon(Icons.calendar_month_outlined),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButton<DateTime>(
                    isExpanded: true,
                    value: months.contains(vm.selectedMonth)
                        ? vm.selectedMonth
                        : (months.isNotEmpty ? months.first : null),
                    items: months
                        .map((DateTime m) => DropdownMenuItem<DateTime>(
                              value: m,
                              child: Text(
                                '${_monthName(m)} ${m.year}',
                                style: theme.textTheme.titleSmall,
                              ),
                            ))
                        .toList(),
                    onChanged: (DateTime? value) {
                      if (value != null) vm.setMonth(value);
                    },
                  ),
                ),
                Text(
                  '${vm.events.length} eventos',
                  style: theme.textTheme.labelMedium,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // --- Filtro por tipo (US-502) --------------------------------------
        Wrap(
          spacing: 8,
          children: HistoryTypeFilter.values
              .map((HistoryTypeFilter f) => FilterChip(
                    label: Text(f.label),
                    selected: vm.typeFilter == f,
                    onSelected: (_) => vm.setTypeFilter(f),
                  ))
              .toList(),
        ),
        const SizedBox(height: 12),

        // --- Contenido del periodo/tipo seleccionado -----------------------
        if (vm.events.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Column(
              children: <Widget>[
                Icon(Icons.filter_alt_off_outlined,
                    size: 40, color: theme.colorScheme.outline),
                const SizedBox(height: 8),
                Text(
                  'Sin eventos de tipo "${vm.typeFilter.label}" en '
                  '${vm.selectedMonthLabel}.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.outline),
                ),
              ],
            ),
          )
        else ...<Widget>[
          // --- Gráfica de eventos por día ----------------------------------
          if (perDay.isNotEmpty) ...<Widget>[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Eventos por día',
                        style: theme.textTheme.titleMedium),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 160,
                      child: _DailyEventsChart(
                        data: perDay,
                        maxY: (maxCount + 1).toDouble(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],

          // --- Lista de eventos --------------------------------------------
          Card(
            child: Column(
              children: <Widget>[
                for (int i = 0; i < vm.events.length; i++) ...<Widget>[
                  EventListTile(event: vm.events[i]),
                  if (i < vm.events.length - 1)
                    const Divider(height: 1, indent: 16, endIndent: 16),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        Text(
          'Retención mínima: 1 mes. Filtra por mes para revisar periodos '
          'anteriores.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall
              ?.copyWith(color: theme.colorScheme.outline),
        ),
      ],
    );
  }

  static const List<String> _monthsEs = <String>[
    'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio',
    'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
  ];

  static String _monthName(DateTime m) => _monthsEs[m.month - 1];
}

/// Gráfica de barras: cantidad de eventos por día del mes seleccionado.
class _DailyEventsChart extends StatelessWidget {
  const _DailyEventsChart({required this.data, required this.maxY});

  final Map<int, int> data;
  final double maxY;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<int> days = data.keys.toList()..sort();

    return BarChart(
      BarChartData(
        maxY: maxY,
        barTouchData: BarTouchData(enabled: false),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: 1,
          getDrawingHorizontalLine: (double _) => FlLine(
            color: theme.colorScheme.outlineVariant,
            strokeWidth: 1,
          ),
        ),
        borderData: FlBorderData(show: false),
        barGroups: days
            .map((int day) => BarChartGroupData(
                  x: day,
                  barRods: <BarChartRodData>[
                    BarChartRodData(
                      toY: data[day]!.toDouble(),
                      color: AppColors.eventDispense,
                      width: 8,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ],
                ))
            .toList(),
        titlesData: FlTitlesData(
          show: true,
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: const AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              interval: 1,
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 5,
              getTitlesWidget: (double value, TitleMeta meta) {
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    value.toInt().toString(),
                    style: theme.textTheme.labelSmall,
                  ),
                );
              },
            ),
          ),
        ),
      ),
      duration: const Duration(milliseconds: 300),
    );
  }
}
