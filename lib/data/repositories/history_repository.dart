import 'dart:async';
import 'dart:math';

import 'package:intl/intl.dart';

import '../../core/constants/app_config.dart';
import '../models/activity_event.dart';
import '../services/rtdb_service.dart';

/// Categoría de evento para el filtro del historial (US-502).
///
/// - [dispense]: dispensaciones (por horario o manuales).
/// - [alert]: alertas de nivel bajo (comida/agua).
/// - [error]: errores del dispositivo.
enum HistoryTypeFilter { all, dispense, alert, error }

extension HistoryTypeFilterLabel on HistoryTypeFilter {
  String get label {
    switch (this) {
      case HistoryTypeFilter.all:
        return 'Todos';
      case HistoryTypeFilter.dispense:
        return 'Dispensaciones';
      case HistoryTypeFilter.alert:
        return 'Alertas';
      case HistoryTypeFilter.error:
        return 'Errores';
    }
  }
}

/// Historial de eventos (`/devices/{deviceId}/events`) + filtro mensual.
///
/// Retención mínima ≥ 1 mes (US-505): el filtro por mes se aplica en la app
/// sobre los timestamps (epoch ms).
class HistoryRepository {
  HistoryRepository({required RtdbService rtdbService}) : _rtdb = rtdbService;

  final RtdbService _rtdb;

  final List<ActivityEvent> _demoEvents = <ActivityEvent>[];
  bool _demoSeeded = false;

  /// Escucha los eventos (más recientes primero).
  Stream<List<ActivityEvent>> watchEvents(String deviceId) {
    if (AppConfig.isDemo) {
      _seedDemo();
      return Stream<List<ActivityEvent>>.value(
        List<ActivityEvent>.unmodifiable(_demoEvents),
      );
    }
    return _rtdb.watchEvents(deviceId);
  }

  /// Filtra eventos de un mes/año específico (DateTime con año y mes).
  static List<ActivityEvent> filterByMonth(
    List<ActivityEvent> events,
    DateTime month,
  ) {
    return events.where((ActivityEvent e) {
      final DateTime d = DateTime.fromMillisecondsSinceEpoch(e.timestamp);
      return d.year == month.year && d.month == month.month;
    }).toList();
  }

  /// Filtra eventos por categoría (US-502: dispense | alert | error).
  static List<ActivityEvent> filterByType(
    List<ActivityEvent> events,
    HistoryTypeFilter filter,
  ) {
    switch (filter) {
      case HistoryTypeFilter.all:
        return List<ActivityEvent>.unmodifiable(events);
      case HistoryTypeFilter.dispense:
        return events
            .where((ActivityEvent e) =>
                e.type.startsWith('dispense') || e.type == 'manual_dispense')
            .toList();
      case HistoryTypeFilter.alert:
        return events
            .where((ActivityEvent e) =>
                e.type == 'low_food' || e.type == 'low_water')
            .toList();
      case HistoryTypeFilter.error:
        return events
            .where((ActivityEvent e) => e.type == 'error')
            .toList();
    }
  }

  /// Meses con eventos disponibles (año, mes) para el selector de historial.
  static List<DateTime> availableMonths(List<ActivityEvent> events) {
    final Set<String> keys = <String>{};
    final List<DateTime> months = <DateTime>[];
    for (final ActivityEvent e in events) {
      final DateTime d = DateTime.fromMillisecondsSinceEpoch(e.timestamp);
      final String key = '${d.year}-${d.month}';
      if (keys.add(key)) months.add(DateTime(d.year, d.month));
    }
    months.sort((DateTime a, DateTime b) => b.compareTo(a)); // desc
    return months;
  }

  /// Genera eventos de ejemplo distribuidos en el mes actual (modo demo).
  void _seedDemo() {
    if (_demoSeeded) return;
    _demoSeeded = true;

    final Random rnd = Random(42);
    final DateTime now = DateTime.now();
    final int todayDay = now.day;

    const List<Map<String, String>> templates = <Map<String, String>>[
      <String, String>{'type': 'dispense_food', 'origin': 'local_schedule'},
      <String, String>{'type': 'dispense_water', 'origin': 'local_schedule'},
      <String, String>{'type': 'manual_dispense', 'origin': 'manual_app'},
      <String, String>{'type': 'low_water', 'origin': 'system'},
      <String, String>{'type': 'low_food', 'origin': 'system'},
      <String, String>{'type': 'error', 'origin': 'system'},
    ];

    for (int day = 1; day <= todayDay; day++) {
      final int count = 2 + rnd.nextInt(3); // 2 a 4 eventos por día
      for (int i = 0; i < count; i++) {
        final Map<String, String> t =
            templates[rnd.nextInt(templates.length)];
        final DateTime ts = DateTime(
          now.year,
          now.month,
          day,
          6 + rnd.nextInt(16),
          rnd.nextInt(60),
        );
        if (ts.isAfter(now)) continue;
        final bool isFood = t['type']!.contains('food');
        final bool isWater = t['type']!.contains('water');
        _demoEvents.add(ActivityEvent(
          eventId: 'e_${day}_$i',
          type: t['type']!,
          origin: t['origin']!,
          timestamp: ts.millisecondsSinceEpoch,
          amountG: isFood ? (30 + rnd.nextInt(6) * 10) : 0,
          amountMl: isWater ? (30 + rnd.nextInt(6) * 10) : 0,
          detail: t['type'] == 'error'
              ? 'Fallo simulado de sensor (demo)'
              : '',
          success: t['type'] != 'error',
        ));
      }
    }
    _demoEvents.sort((ActivityEvent a, ActivityEvent b) =>
        b.timestamp.compareTo(a.timestamp));
  }

  /// Etiqueta legible de un mes ("octubre 2026").
  static String monthLabel(DateTime month) =>
      DateFormat('MMMM yyyy', 'es').format(month);
}
