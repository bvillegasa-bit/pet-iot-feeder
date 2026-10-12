import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/constants/app_strings.dart';
import '../../data/models/feeding_schedule.dart';
import '../../data/repositories/schedule_repository.dart';

/// ViewModel de horarios: lista, crear, editar, activar/desactivar y eliminar.
///
/// La ejecución ocurre en el ESP32 (ADR-003); aquí solo se persiste en RTDB.
class ScheduleViewModel extends ChangeNotifier {
  ScheduleViewModel({required ScheduleRepository repository})
      : _repository = repository;

  final ScheduleRepository _repository;

  StreamSubscription<List<FeedingSchedule>>? _sub;
  String? _deviceId;

  List<FeedingSchedule> schedules = <FeedingSchedule>[];
  bool isLoading = true;
  bool isSaving = false;
  String? errorMessage;
  String? successMessage;

  /// Inicia la escucha de horarios del dispositivo.
  void start(String deviceId) {
    if (_deviceId == deviceId && _sub != null) return;
    stop();
    _deviceId = deviceId;
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    _sub = _repository.watchSchedules(deviceId).listen(
      (List<FeedingSchedule> list) {
        schedules = list;
        isLoading = false;
        errorMessage = null;
        notifyListeners();
      },
      onError: (Object e) {
        isLoading = false;
        errorMessage = 'No se pudieron cargar los horarios: $e';
        notifyListeners();
      },
    );
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
  }

  /// Busca un horario por id (para el formulario de edición).
  FeedingSchedule? findById(String scheduleId) {
    for (final FeedingSchedule s in schedules) {
      if (s.scheduleId == scheduleId) return s;
    }
    return null;
  }

  /// Crea un nuevo horario con id único.
  FeedingSchedule newSchedule() {
    return FeedingSchedule(
      scheduleId:
          's_${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}',
      time: '07:00',
      target: 'both',
      foodAmountG: 50,
      waterAmountMl: 50,
      days: <int>[1, 2, 3, 4, 5, 6, 7],
      enabled: true,
      createdAt: DateTime.now().millisecondsSinceEpoch,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
  }

  /// Guarda (crea o actualiza) un horario. Devuelve true si fue exitoso.
  Future<bool> save(FeedingSchedule schedule) async {
    final String? deviceId = _deviceId;
    if (deviceId == null) return false;
    isSaving = true;
    errorMessage = null;
    successMessage = null;
    notifyListeners();
    try {
      await _repository.saveSchedule(
        deviceId,
        schedule.copyWith(
          createdAt: schedule.createdAt == 0
              ? DateTime.now().millisecondsSinceEpoch
              : schedule.createdAt,
          updatedAt: DateTime.now().millisecondsSinceEpoch,
        ),
      );
      successMessage = AppStrings.scheduleSaved;
      return true;
    } catch (e) {
      errorMessage = e.toString();
      return false;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  /// Activa/desactiva un horario.
  Future<void> toggle(FeedingSchedule schedule) async {
    await save(schedule.copyWith(enabled: !schedule.enabled));
  }

  /// Elimina un horario. Devuelve true si fue exitoso.
  Future<bool> delete(String scheduleId) async {
    final String? deviceId = _deviceId;
    if (deviceId == null) return false;
    isSaving = true;
    errorMessage = null;
    notifyListeners();
    try {
      await _repository.deleteSchedule(deviceId, scheduleId);
      successMessage = AppStrings.scheduleDeleted;
      return true;
    } catch (e) {
      errorMessage = e.toString();
      return false;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  void clearMessages() {
    successMessage = null;
    errorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}
