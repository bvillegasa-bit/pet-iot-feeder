import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/constants/app_config.dart';
import '../../core/constants/app_strings.dart';
import '../../data/models/device.dart';
import '../../data/repositories/device_repository.dart';

/// ViewModel del dashboard: niveles en tiempo real (stream RTDB),
/// estado de conexión (RTDB + LWT MQTT) y dispensación manual configurable.
class DashboardViewModel extends ChangeNotifier {
  DashboardViewModel({required DeviceRepository deviceRepository})
      : _repository = deviceRepository;

  final DeviceRepository _repository;

  StreamSubscription<Device>? _deviceSub;
  StreamSubscription<Map<String, dynamic>>? _telemetrySub;
  StreamSubscription<Map<String, dynamic>>? _statusSub;
  StreamSubscription<bool>? _connectionSub;
  String? _deviceId;

  Device? device;
  bool isLoading = true;

  /// true mientras se envía el comando (no confundir con el estado real).
  bool isSendingCommand = false;
  bool mqttConnected = false;
  String? errorMessage;
  String? feedback; // mensaje de éxito/feedback tras dispensar

  /// Historial del último estado para detectar transiciones (US-304).
  String? _lastStatus;

  int get foodLevel => device?.foodLevel ?? 0;
  int get waterLevel => device?.waterLevel ?? 0;
  bool get isOnline => device?.online ?? false;
  String get status => device?.status ?? 'idle';

  /// El dispositivo está ejecutando una dispensación ahora mismo (US-304).
  bool get isDeviceDispensing => status == 'dispensing';

  /// Cualquier operación en curso que deba deshabilitar los botones.
  bool get isBusy => isSendingCommand || isDeviceDispensing;

  int get lastSeen => device?.lastSeen ?? 0;

  /// Inicia la escucha del dispositivo (stream RTDB + MQTT + LWT).
  void start(String deviceId) {
    if (_deviceId == deviceId && _deviceSub != null) return;
    stop();
    _deviceId = deviceId;
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    _deviceSub = _repository.watchDevice(deviceId).listen(
      (Device d) {
        _applyDevice(d);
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

    // Telemetría MQTT en vivo: feedback inmediato de niveles/estado.
    _telemetrySub = _repository.telemetryStream.listen(
      (Map<String, dynamic> data) => _applyTelemetry(data),
      onError: (_) {},
    );

    // Estado/LWT del ESP32 (MQTT): online/offline + lastSeen (US-203/204).
    _statusSub = _repository.deviceStatusStream.listen(
      (Map<String, dynamic> data) => _applyStatus(data),
      onError: (_) {},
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

  void _applyDevice(Device d) {
    final String? previous = _lastStatus;
    device = d;
    _lastStatus = d.status;
    // Feedback al finalizar una dispensación liderada por el dispositivo.
    if (previous == 'dispensing' && d.status == 'idle') {
      feedback = AppStrings.dispenseCompleted;
    }
  }

  void _applyTelemetry(Map<String, dynamic> data) {
    final Device? current = device;
    if (current == null) return;
    final String? newStatus =
        data['status'] is String ? data['status'] as String : null;
    if (_lastStatus == 'dispensing' && newStatus == 'idle') {
      feedback = AppStrings.dispenseCompleted;
    }
    if (newStatus != null) _lastStatus = newStatus;
    device = current.copyWith(
      foodLevel:
          data['foodLevel'] is num ? (data['foodLevel'] as num).toInt() : null,
      waterLevel:
          data['waterLevel'] is num ? (data['waterLevel'] as num).toInt() : null,
      status: newStatus,
      lastSeen: data['ts'] is num
          ? (data['ts'] as num).toInt()
          : DateTime.now().millisecondsSinceEpoch,
      online: true,
    );
    notifyListeners();
  }

  void _applyStatus(Map<String, dynamic> data) {
    final Device? current = device;
    if (current == null) return;
    final bool online = data['online'] != false;
    final int lastSeen = data['lastSeen'] is num
        ? (data['lastSeen'] as num).toInt()
        : data['ts'] is num
            ? (data['ts'] as num).toInt()
            : DateTime.now().millisecondsSinceEpoch;
    device = current.copyWith(
      online: online,
      status: data['status'] is String ? data['status'] as String : null,
      lastSeen: lastSeen,
    );
    notifyListeners();
  }

  /// Detiene las suscripciones (al salir del dashboard).
  void stop() {
    _deviceSub?.cancel();
    _telemetrySub?.cancel();
    _statusSub?.cancel();
    _connectionSub?.cancel();
    _deviceSub = null;
    _telemetrySub = null;
    _statusSub = null;
    _connectionSub = null;
  }

  /// Dispensa comida vía MQTT (`{action:"dispense_food", grams:N}`, QoS 1).
  Future<void> dispenseFood({int? grams}) => dispense(
        target: 'food',
        amount: grams ?? AppConfig.defaultDispenseAmount,
      );

  /// Dispensa agua vía MQTT (`{action:"dispense_water", ml:N}`, QoS 1).
  Future<void> dispenseWater({int? ml}) => dispense(
        target: 'water',
        amount: ml ?? AppConfig.defaultDispenseAmount,
      );

  /// Dispensa [amount] gramos (comida) o mililitros (agua) según [target].
  Future<void> dispense({
    required String target,
    required int amount,
  }) async {
    final String? deviceId = _deviceId;
    if (deviceId == null || isSendingCommand) return;

    final bool isFood = target == 'food';
    final String unit = isFood ? '$amount g' : '$amount ml';

    isSendingCommand = true;
    feedback = null;
    errorMessage = null;
    notifyListeners();

    try {
      await _repository.dispense(
        deviceId: deviceId,
        target: target,
        amount: amount,
      );
      feedback = _repository.mqtt.isConnected || AppConfig.isDemo
          ? (AppConfig.isDemo
              ? '${AppStrings.dispenseDemoOk} ($unit)'
              : '${AppStrings.dispenseSuccess} ($unit)')
          : AppStrings.dispenseDemoOk;
    } catch (e) {
      errorMessage = 'No se pudo dispensar: $e';
    } finally {
      isSendingCommand = false;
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
