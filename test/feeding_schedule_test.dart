import 'package:flutter_test/flutter_test.dart';
import 'package:pet_iot_feeder/data/models/feeding_schedule.dart';

void main() {
  test('FeedingSchedule.fromMap/toMap respetan el contrato del firmware', () {
    // Campos leídos por scheduler.cpp / firebase_helper.cpp del ESP32.
    final Map<String, dynamic> raw = <String, dynamic>{
      'time': '07:30',
      'target': 'food',
      'foodAmount_g': 120,
      'waterAmount_ml': 0,
      'days': <int>[1, 3, 5],
      'enabled': true,
      'createdAt': 1000,
      'updatedAt': 2000,
    };

    final FeedingSchedule s = FeedingSchedule.fromMap('s1', raw);

    expect(s.time, '07:30');
    expect(s.target, 'food');
    expect(s.foodAmountG, 120);
    expect(s.waterAmountMl, 0);
    expect(s.days, <int>[1, 3, 5]);
    expect(s.enabled, isTrue);

    // Roundtrip: el mapa serializado mantiene las claves del contrato.
    final Map<String, dynamic> out = s.toMap();
    expect(out['time'], '07:30');
    expect(out['target'], 'food');
    expect(out['foodAmount_g'], 120);
    expect(out['waterAmount_ml'], 0);
    expect(out['days'], <int>[1, 3, 5]);
    expect(out['enabled'], isTrue);
  });

  test('FeedingSchedule.fromMap usa valores por defecto tolerantes', () {
    final FeedingSchedule s = FeedingSchedule.fromMap('s2', null);
    expect(s.time, '07:00');
    expect(s.target, 'both');
    expect(s.foodAmountG, 50);
    expect(s.waterAmountMl, 50);
    expect(s.days, <int>[1, 2, 3, 4, 5, 6, 7]);
    expect(s.enabled, isTrue);
  });

  test('daysLabel y targetLabel generan etiquetas legibles', () {
    final FeedingSchedule s = FeedingSchedule(
      scheduleId: 's3',
      time: '18:00',
      target: 'water',
      days: <int>[1, 2, 3],
    );
    expect(s.daysLabel, 'LMX');
    expect(s.targetLabel, 'Solo agua');

    final FeedingSchedule both =
        s.copyWith(target: 'both', days: <int>[7]);
    expect(both.targetLabel, 'Comida y agua');
    expect(both.daysLabel, 'D');
  });
}
