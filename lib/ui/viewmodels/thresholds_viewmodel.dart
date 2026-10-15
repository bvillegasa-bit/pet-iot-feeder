import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/models/device_thresholds.dart';
import '../../data/repositories/device_repository.dart';

/// ViewModel de umbrales de alerta por dispositivo (US-604/US-605).
///
/// Escucha `/devices/{deviceId}/config/thresholds` y permite persistir
/// cambios (RTDB en modo real; memoria en modo demo).
class ThresholdsViewModel extends ChangeNotifier {
  ThresholdsViewModel({required DeviceRepository repository})
      : _repository = repository;

  final DeviceRepository _repository;

  StreamSubscription<DeviceThresholds>? _sub;
  String? _deviceId;

  DeviceThresholds _thresholds = DeviceThresholds.defaults;
  DeviceThresholds get thresholds => _thresholds;

  bool isLoading = true;
  bool isSaving = false;
  String? errorMessage;
  String? feedback;

  /// Inicia la escucha de los umbrales del dispositivo.
  void start(String deviceId) {
    if (_deviceId == deviceId && _sub != null) return;
    stop();
    _deviceId = deviceId;
    isLoading = true;
    errorMessage = null;
    feedback = null;
    notifyListeners();

    _sub = _repository.watchThresholds(deviceId).listen(
      (DeviceThresholds t) {
        _thresholds = t;
        isLoading = false;
        errorMessage = null;
        notifyListeners();
      },
      onError: (Object e) {
        isLoading = false;
        errorMessage = 'No se pudieron cargar los umbrales: $e';
        notifyListeners();
      },
    );
  }

  /// Persiste los umbrales editados. Devuelve true si se guardó.
  Future<bool> save({
    required int food,
    required int water,
    required int cooldownMinutes,
  }) async {
    final String? deviceId = _deviceId;
    if (deviceId == null || isSaving) return false;

    isSaving = true;
    errorMessage = null;
    feedback = null;
    notifyListeners();

    try {
      await _repository.saveThresholds(
        deviceId,
        DeviceThresholds(
          food: food,
          water: water,
          cooldownMinutes: cooldownMinutes,
        ),
      );
      feedback = 'Umbrales guardados correctamente.';
      return true;
    } catch (e) {
      errorMessage = 'No se pudieron guardar los umbrales: $e';
      return false;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}
