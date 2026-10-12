import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/constants/app_strings.dart';
import '../../data/models/device.dart';
import '../../data/repositories/device_repository.dart';

/// ViewModel del dashboard: niveles en tiempo real (stream RTDB),
/// telemetría MQTT y dispensación manual.
class DashboardViewModel extends ChangeNotifier {
  DashboardViewModel({required DeviceRepository deviceRepository})
      : _repository = deviceRepository;

  final DeviceRepository _repository;

  StreamSubscription<Device>? _deviceSub;
  StreamSubscription<Map<String, dynamic>>? _telemetrySub;
  StreamSubscription<bool>? _connectionSub;
  String? _deviceId;

  Device? device;
  bool isLoading = true;
  bool isDispensing = false;
  bool mqttConnected = false;
  String? errorMessage;
  String? feedback; // mensaje de éxito/feedback tras dispensar

  int get foodLevel => device?.foodLevel ?? 0;
  int get waterLevel => device?.waterLevel ?? 0;
  bool get isOnline => device?.online ?? false;
  String get status => device?.status ?? 'idle';

  /// Inicia la escucha del dispositivo (stream RTDB + MQTT).
  void start(String deviceId) {
    if (_deviceId == deviceId && _deviceSub != null) return;
    stop();
    _deviceId = deviceId;
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    _deviceSub = _repository.watchDevice(deviceId).listen(
      (Device d) {
        device = d;
        isLoading = false;
        errorMessage = null;
        notifyListeners();
      },
      onError: (Object e) {
        isLoading = false;
        errorMessage = 'No se pudo cargar el dispositivo: $e';
        notifyListeners();
      },
    );

    // Telemetría MQTT en vivo: sobrescribe niveles para feedback inmediato.
    _telemetrySub = _repository.telemetryStream.listen(
      (Map<String, dynamic> data) {
        final Device? current = device;
        if (current == null) return;
        device = current.copyWith(
          foodLevel: data['foodLevel'] is num
              ? (data['foodLevel'] as num).toInt()
              : null,
          waterLevel: data['waterLevel'] is num
              ? (data['waterLevel'] as num).toInt()
              : null,
          status: data['status'] is String ? data['status'] as String : null,
        );
        notifyListeners();
      },
    );

    _connectionSub = _repository.brokerConnectionStream.listen(
      (bool connected) {
        mqttConnected = connected;
        notifyListeners();
      },
    );

    // Conexión al broker (no bloquea el stream de RTDB si falla).
    _repository.connectMqtt(deviceId).catchError((Object e) {
      errorMessage = 'MQTT no disponible: $e';
      notifyListeners();
      return null;
    });
  }

  /// Detiene las suscripciones (al salir del dashboard).
  void stop() {
    _deviceSub?.cancel();
    _telemetrySub?.cancel();
    _connectionSub?.cancel();
    _deviceSub = null;
    _telemetrySub = null;
    _connectionSub = null;
  }

  /// Dispensa comida vía MQTT (`{action:"dispense_food", portions:1}`).
  Future<void> dispenseFood({int portions = 1}) =>
      _dispense(target: 'food', portions: portions);

  /// Dispensa agua vía MQTT (`{action:"dispense_water", portions:1}`).
  Future<void> dispenseWater({int portions = 1}) =>
      _dispense(target: 'water', portions: portions);

  Future<void> _dispense({
    required String target,
    required int portions,
  }) async {
    final String? deviceId = _deviceId;
    if (deviceId == null || isDispensing) return;

    isDispensing = true;
    feedback = null;
    errorMessage = null;
    notifyListeners();

    try {
      await _repository.dispense(
        deviceId: deviceId,
        target: target,
        portions: portions,
      );
      // En modo demo (broker desconectado) el mensaje indica simulación.
      feedback = _repository.mqtt.isConnected
          ? AppStrings.dispenseSuccess
          : AppStrings.dispenseDemoOk;
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      isDispensing = false;
      notifyListeners();
    }
  }

  /// Limpia mensajes de feedback/error.
  void clearMessages() {
    feedback = null;
    errorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}
