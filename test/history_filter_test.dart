import 'package:flutter_test/flutter_test.dart';
import 'package:pet_iot_feeder/data/models/activity_event.dart';
import 'package:pet_iot_feeder/data/repositories/history_repository.dart';

ActivityEvent _event({
  required String id,
  required String type,
  required DateTime date,
  String origin = 'local_schedule',
}) {
  return ActivityEvent(
    eventId: id,
    type: type,
    origin: origin,
    timestamp: date.millisecondsSinceEpoch,
  );
}

void main() {
  final DateTime oct15 = DateTime(2026, 10, 15, 8);
  final DateTime oct20 = DateTime(2026, 10, 20, 18);
  final DateTime sep5 = DateTime(2026, 9, 5, 9);
  final DateTime nov1 = DateTime(2026, 11, 1, 7);

  final List<ActivityEvent> events = <ActivityEvent>[
    _event(id: 'a', type: 'dispense_food', date: oct15),
    _event(id: 'b', type: 'dispense_water', date: oct20),
    _event(
      id: 'c',
      type: 'manual_dispense',
      date: oct20,
      origin: 'manual_app',
    ),
    _event(id: 'd', type: 'low_food', date: oct15, origin: 'system'),
    _event(id: 'e', type: 'low_water', date: sep5, origin: 'system'),
    _event(id: 'f', type: 'error', date: nov1, origin: 'system'),
  ];

  group('HistoryRepository.filterByMonth (US-503)', () {
    test('filtra por año y mes', () {
      final List<ActivityEvent> oct =
          HistoryRepository.filterByMonth(events, DateTime(2026, 10));
      expect(oct.length, 4);
      expect(oct.every((ActivityEvent e) {
        final DateTime d = DateTime.fromMillisecondsSinceEpoch(e.timestamp);
        return d.year == 2026 && d.month == 10;
      }), isTrue);

      final List<ActivityEvent> sep =
          HistoryRepository.filterByMonth(events, DateTime(2026, 9));
      expect(sep.length, 1);
      expect(sep.first.eventId, 'e');
    });
  });

  group('HistoryRepository.filterByType (US-502)', () {
    test('all devuelve todos los eventos', () {
      final List<ActivityEvent> all = HistoryRepository.filterByType(
        events,
        HistoryTypeFilter.all,
      );
      expect(all.length, events.length);
    });

    test('dispense incluye manual y por horario', () {
      final List<ActivityEvent> disp = HistoryRepository.filterByType(
        events,
        HistoryTypeFilter.dispense,
      );
      expect(disp.map((ActivityEvent e) => e.eventId).toSet(),
          <String>{'a', 'b', 'c'});
    });

    test('alert incluye low_food y low_water', () {
      final List<ActivityEvent> alerts = HistoryRepository.filterByType(
        events,
        HistoryTypeFilter.alert,
      );
      expect(alerts.map((ActivityEvent e) => e.eventId).toSet(),
          <String>{'d', 'e'});
    });

    test('error incluye solo errores', () {
      final List<ActivityEvent> errs = HistoryRepository.filterByType(
        events,
        HistoryTypeFilter.error,
      );
      expect(errs.length, 1);
      expect(errs.first.eventId, 'f');
    });

    test('mes + tipo combinados', () {
      final List<ActivityEvent> octAlerts = HistoryRepository.filterByType(
        HistoryRepository.filterByMonth(events, DateTime(2026, 10)),
        HistoryTypeFilter.alert,
      );
      expect(octAlerts.length, 1);
      expect(octAlerts.first.eventId, 'd');
    });
  });

  group('HistoryRepository.availableMonths', () {
    test('devuelve meses únicos ordenados desc', () {
      final List<DateTime> months = HistoryRepository.availableMonths(events);
      expect(months.length, 3);
      expect(months.first, DateTime(2026, 11));
      expect(months.last, DateTime(2026, 9));
    });

    test('lista vacía cuando no hay eventos', () {
      expect(HistoryRepository.availableMonths(<ActivityEvent>[]), isEmpty);
    });
  });
}
