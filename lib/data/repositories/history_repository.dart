import 'dart:async';
import 'dart:math';

import 'package:intl/intl.dart';

import '../../core/constants/app_config.dart';
import '../models/activity_event.dart';
import '../services/rtdb_service.dart';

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
