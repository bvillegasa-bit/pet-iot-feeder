import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/constants/app_config.dart';
import '../../core/constants/app_strings.dart';
import '../../data/models/feeding_schedule.dart';
import '../../data/repositories/schedule_repository.dart';

/// ViewModel de horarios: lista, crear, editar, activar/desactivar y eliminar.
///
/// La ejecución ocurre en el ESP32 (ADR-003); aquí solo se persiste en RTDB.
/// **US-404/405:** tras guardar, el horario queda "pendiente" hasta que el
/// nodo de RTDB refleja la escritura (real) o tras un breve retardo (demo),
/// momento en que se muestra como "sincronizado".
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

  /// Horarios con cambio local aún no confirmado por RTDB/ESP32.
  final Set<String> _pendingIds = <String>{};
  final Map<String, int> _savedUpdatedAt = <String, int>{};
  final Map<String, Timer> _syncTimers = <String, Timer>{};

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
        _reconcilePending(list);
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

  // --------------------------------------------------------------------------
  // Estado de sincronización (US-404/405)
  // --------------------------------------------------------------------------

  /// true si ningún horario tiene cambios pendientes de sincronizar.
  bool get isSynced => _pendingIds.isEmpty;

  /// true si hay al menos un horario pendiente.
  bool get hasPending => _pendingIds.isNotEmpty;

  /// Cantidad de horarios pendientes de sincronizar.
  int get pendingCount => _pendingIds.length;

  /// ¿El horario [scheduleId] tiene cambios pendientes?
  bool isPending(String scheduleId) => _pendingIds.contains(scheduleId);

  /// Lista de horarios activos (habilitados).
  List<FeedingSchedule> get activeSchedules =>
      schedules.where((FeedingSchedule s) => s.enabled).toList();

  /// Lista de horarios inactivos (deshabilitados).
  List<FeedingSchedule> get inactiveSchedules =>
      schedules.where((FeedingSchedule s) => !s.enabled).toList();

  void _reconcilePending(List<FeedingSchedule> list) {
    final Set<String> ids =
        list.map((FeedingSchedule s) => s.scheduleId).toSet();
    _pendingIds.removeWhere((String id) {
      if (!ids.contains(id)) {
        _savedUpdatedAt.remove(id);
        return true;
      }
      final FeedingSchedule s =
          list.firstWhere((FeedingSchedule e) => e.scheduleId == id);
      final int? savedTs = _savedUpdatedAt[id];
      if (savedTs != null && s.updatedAt >= savedTs) {
        _savedUpdatedAt.remove(id);
        return true;
      }
      return false;
    });
  }

  void _scheduleDemoSync(String scheduleId) {
    _syncTimers[scheduleId]?.cancel();
    _syncTimers[scheduleId] = Timer(const Duration(milliseconds: 1200), () {
      _syncTimers.remove(scheduleId);
      _savedUpdatedAt.remove(scheduleId);
      if (_pendingIds.remove(scheduleId)) notifyListeners();
    });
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

    final FeedingSchedule updated = schedule.copyWith(
      createdAt: schedule.createdAt == 0
          ? DateTime.now().millisecondsSinceEpoch
          : schedule.createdAt,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );

    try {
      await _repository.saveSchedule(deviceId, updated);
      // Marcar como pendiente hasta confirmar sincronización (US-404).
      _savedUpdatedAt[updated.scheduleId] = updated.updatedAt;
      _pendingIds.add(updated.scheduleId);
      if (AppConfig.isDemo) _scheduleDemoSync(updated.scheduleId);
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
      _pendingIds.remove(scheduleId);
      _savedUpdatedAt.remove(scheduleId);
      _syncTimers.remove(scheduleId)?.cancel();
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
    for (final Timer t in _syncTimers.values) {
      t.cancel();
    }
    _syncTimers.clear();
    stop();
    super.dispose();
  }
}
