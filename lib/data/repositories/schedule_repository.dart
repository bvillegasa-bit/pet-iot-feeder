import 'dart:async';

import '../../core/constants/app_config.dart';
import '../models/feeding_schedule.dart';
import '../services/rtdb_service.dart';

/// CRUD de horarios en RTDB (`/devices/{deviceId}/schedules`).
///
/// La ejecución es local en el ESP32 (ADR-003); la app solo persiste los
/// cambios y el firmware los sincroniza desde RTDB.
///
/// Modo demo: lista en memoria con dos horarios de ejemplo.
class ScheduleRepository {
  ScheduleRepository({required RtdbService rtdbService}) : _rtdb = rtdbService;

  final RtdbService _rtdb;

  final List<FeedingSchedule> _demoSchedules = <FeedingSchedule>[
    FeedingSchedule(
      scheduleId: 's_demo_1',
      time: '07:00',
      target: 'both',
      foodAmountG: 50,
      waterAmountMl: 50,
      days: <int>[1, 2, 3, 4, 5, 6, 7],
      enabled: true,
      createdAt: DateTime.now().millisecondsSinceEpoch,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    ),
    FeedingSchedule(
      scheduleId: 's_demo_2',
      time: '19:00',
      target: 'food',
      foodAmountG: 70,
      waterAmountMl: 0,
      days: <int>[1, 2, 3, 4, 5],
      enabled: true,
      createdAt: DateTime.now().millisecondsSinceEpoch,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    ),
  ];
  final StreamController<List<FeedingSchedule>> _demoController =
      StreamController<List<FeedingSchedule>>.broadcast();

  /// Escucha la lista de horarios (ordenada por hora).
  Stream<List<FeedingSchedule>> watchSchedules(String deviceId) {
    if (AppConfig.isDemo) {
      return _watchDemo();
    }
    return _rtdb.watchSchedules(deviceId);
  }

  Stream<List<FeedingSchedule>> _watchDemo() async* {
    yield _sorted(List<FeedingSchedule>.of(_demoSchedules));
    yield* _demoController.stream;
  }

  /// Crea o actualiza un horario.
  Future<void> saveSchedule(
    String deviceId,
    FeedingSchedule schedule,
  ) async {
    if (AppConfig.isDemo) {
      final int now = DateTime.now().millisecondsSinceEpoch;
      final int index = _demoSchedules
          .indexWhere((FeedingSchedule s) => s.scheduleId == schedule.scheduleId);
      final FeedingSchedule updated = schedule.copyWith(updatedAt: now);
      if (index >= 0) {
        _demoSchedules[index] = updated;
      } else {
        _demoSchedules.add(updated);
      }
      _emitDemo();
      return;
    }
    await _rtdb.saveSchedule(deviceId, schedule);
  }

  /// Elimina un horario.
  Future<void> deleteSchedule(String deviceId, String scheduleId) async {
    if (AppConfig.isDemo) {
      _demoSchedules
          .removeWhere((FeedingSchedule s) => s.scheduleId == scheduleId);
      _emitDemo();
      return;
    }
    await _rtdb.deleteSchedule(deviceId, scheduleId);
  }

  void _emitDemo() {
    if (!_demoController.isClosed) {
      _demoController.add(_sorted(List<FeedingSchedule>.of(_demoSchedules)));
    }
  }

  List<FeedingSchedule> _sorted(List<FeedingSchedule> list) {
    list.sort((FeedingSchedule a, FeedingSchedule b) =>
        a.time.compareTo(b.time));
    return list;
  }
}
