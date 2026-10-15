import 'package:flutter_test/flutter_test.dart';
import 'package:pet_iot_feeder/data/models/device_thresholds.dart';

void main() {
  group('DeviceThresholds (US-604/US-605)', () {
    test('valores por defecto coinciden con Cloud Functions', () {
      const DeviceThresholds t = DeviceThresholds();
      expect(t.food, 15);
      expect(t.water, 15);
      expect(t.cooldownMinutes, 30);
      expect(DeviceThresholds.defaults, t);
    });

    test('fromMap parsea y aplica clamp de límites', () {
      final DeviceThresholds t = DeviceThresholds.fromMap(<String, dynamic>{
        'food': 20,
        'water': 35,
        'cooldownMinutes': 60,
      });
      expect(t.food, 20);
      expect(t.water, 35);
      expect(t.cooldownMinutes, 60);
    });

    test('fromMap usa defaults si faltan o son inválidos', () {
      final DeviceThresholds empty = DeviceThresholds.fromMap(null);
      expect(empty, DeviceThresholds.defaults);

      final DeviceThresholds partial =
          DeviceThresholds.fromMap(<String, dynamic>{'food': '25'});
      expect(partial.food, 25);
      expect(partial.water, DeviceThresholds.defaultWater);
      // cooldown 0 => se usa el default (30), no 0.
      expect(partial.cooldownMinutes, DeviceThresholds.defaultCooldownMinutes);
    });

    test('fromMap clampea valores fuera de rango', () {
      final DeviceThresholds low =
          DeviceThresholds.fromMap(<String, dynamic>{'food': 1});
      expect(low.food, DeviceThresholds.minLevel); // 5

      final DeviceThresholds high =
          DeviceThresholds.fromMap(<String, dynamic>{'water': 999});
      expect(high.water, DeviceThresholds.maxLevel); // 90
    });

    test('toMap produce la estructura RTDB esperada', () {
      const DeviceThresholds t = DeviceThresholds(
        food: 25,
        water: 30,
        cooldownMinutes: 45,
      );
      expect(t.toMap(), <String, dynamic>{
        'food': 25,
        'water': 30,
        'cooldownMinutes': 45,
      });
    });

    test('copyWith y equality', () {
      const DeviceThresholds t = DeviceThresholds();
      final DeviceThresholds edited = t.copyWith(food: 40);
      expect(edited.food, 40);
      expect(edited.water, t.water);
      expect(edited == t, isFalse);
      expect(t.copyWith() == t, isTrue);
    });
  });
}
