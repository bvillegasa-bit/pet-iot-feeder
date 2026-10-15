import 'dart:async';
import 'dart:math';

import '../../core/constants/app_config.dart';
import '../../core/errors/app_exception.dart';
import '../models/device.dart';
import '../models/device_thresholds.dart';
import '../services/mqtt_service.dart';
import '../services/rtdb_service.dart';

/// Repositorio del dispositivo: combina **RTDB** (estado persistente) y
/// **MQTT** (comandos de baja latencia + telemetría en vivo).
///
/// En modo demo simula niveles que varían periódicamente para poder
/// probar la UI sin Firebase/broker reales, incluyendo la transición de
/// estado `idle → dispensing → idle` al dispensar (US-304).
class DeviceRepository {
  DeviceRepository({
    required RtdbService rtdbService,
    required MqttService mqttService,
  })  : _rtdb = rtdbService,
        _mqtt = mqttService;

  final RtdbService _rtdb;
  final MqttService _mqtt;

  MqttService get mqtt => _mqtt;

  // --------------------------------------------------------------------------
  // Estado del dispositivo (stream)
  // --------------------------------------------------------------------------

  /// Stream del dispositivo completo (niveles en tiempo real desde RTDB).
  Stream<Device> watchDevice(String deviceId) {
    if (AppConfig.isDemo) return _demoDeviceStream(deviceId);
    return _rtdb.watchDevice(deviceId);
  }

  // --- Simulación de modo demo ---------------------------------------------
  int _demoFood = 68;
  int _demoWater = 54;
  int _demoFoodDir = -1;
  int _demoWaterDir = -1;
  int _demoTick = 0;
  String? _demoDeviceId;
  Device? _demoDevice;
  Timer? _demoTimer;
  final StreamController<Device> _demoController =
      StreamController<Device>.broadcast();

  Stream<Device> _demoDeviceStream(String deviceId) {
    _demoDeviceId = deviceId;
    _demoDevice ??= _buildDemoDevice();
    _demoTimer ??=
        Timer.periodic(const Duration(seconds: 3), (_) => _onDemoTick());
    return _emitDemoCurrentThenUpdates();
  }

  Stream<Device> _emitDemoCurrentThenUpdates() async* {
    final Device? current = _demoDevice;
    if (current != null) yield current;
    yield* _demoController.stream;
  }

  Device _buildDemoDevice() {
    final bool low = _demoFood < AppConfig.lowLevelThreshold ||
        _demoWater < AppConfig.lowLevelThreshold;
    return Device(
      deviceId: _demoDeviceId ?? AppConfig.demoDeviceId,
      name: 'PET Feeder 01 (demo)',
      model: 'pet-iot-feeder',
      fw: 'v1.0.0-demo',
      ownerUid: 'demo-uid',
      registeredAt: DateTime.now()
          .subtract(const Duration(days: 7))
          .millisecondsSinceEpoch,
      foodLevel: _demoFood,
      waterLevel: _demoWater,
      foodWeightG: (_demoFood * 3.6).round(), // aprox. depósito 360 g
      waterDistCm: double.parse((30 - _demoWater * 0.2).toStringAsFixed(1)),
      status: low ? 'low' : 'idle',
      lastSeen: DateTime.now().millisecondsSinceEpoch,
      online: true,
    );
  }

  void _onDemoTick() {
    // Mientras "dispensa", no se aplica la deriva natural de niveles.
    if (_demoDevice?.status == 'dispensing') {
      _emitDemo();
      return;
    }
    _demoTick++;
    final Random rnd = Random(_demoTick);

    // Los niveles varían lentamente y rebotan en los extremos.
    if (_demoTick % 4 == 0) {
      _demoFood = (_demoFood + _demoFoodDir * rnd.nextInt(3)).clamp(5, 95);
      if (_demoFood <= 8 || _demoFood >= 92) _demoFoodDir *= -1;
    }
    if (_demoTick % 3 == 0) {
      _demoWater = (_demoWater + _demoWaterDir * rnd.nextInt(3)).clamp(5, 95);
      if (_demoWater <= 8 || _demoWater >= 92) _demoWaterDir *= -1;
    }

    final bool low = _demoFood < AppConfig.lowLevelThreshold ||
        _demoWater < AppConfig.lowLevelThreshold;
    _demoDevice = (_demoDevice ?? _buildDemoDevice()).copyWith(
      foodLevel: _demoFood,
      waterLevel: _demoWater,
      foodWeightG: (_demoFood * 3.6).round(),
      waterDistCm: double.parse((30 - _demoWater * 0.2).toStringAsFixed(1)),
      status: low ? 'low' : 'idle',
      lastSeen: DateTime.now().millisecondsSinceEpoch,
      online: true,
    );
    _emitDemo();
  }

  void _emitDemo() {
    final Device? device = _demoDevice;
    if (device != null && !_demoController.isClosed) {
      _demoController.add(device);
    }
  }

  /// Simula una dispensación: estado `dispensing` y consumo del depósito.
  void _demoDispense(String target, int amount) {
    final Device current = _demoDevice ?? _buildDemoDevice();
    _demoDevice = current.copyWith(
      status: 'dispensing',
      lastSeen: DateTime.now().millisecondsSinceEpoch,
    );
    _emitDemo();

    Timer(const Duration(milliseconds: 1400), () {
      if (_demoController.isClosed) return;
      final Device c = _demoDevice ?? current;
      // Consumo aproximado del depósito según la cantidad dispensada.
      final int delta = ((amount / 20).round()).clamp(1, 20);
      final int newFood =
          target == 'food' ? (_demoFood - delta).clamp(0, 100) : _demoFood;
      final int newWater =
          target == 'water' ? (_demoWater - delta).clamp(0, 100) : _demoWater;
      _demoFood = newFood;
      _demoWater = newWater;
      final bool low = newFood < AppConfig.lowLevelThreshold ||
          newWater < AppConfig.lowLevelThreshold;
      _demoDevice = c.copyWith(
        foodLevel: newFood,
        waterLevel: newWater,
        foodWeightG: (newFood * 3.6).round(),
        waterDistCm: double.parse((30 - newWater * 0.2).toStringAsFixed(1)),
        status: low ? 'low' : 'idle',
        lastSeen: DateTime.now().millisecondsSinceEpoch,
      );
      _emitDemo();
    });
  }

  // --------------------------------------------------------------------------
  // Comandos (MQTT)
  // --------------------------------------------------------------------------

  /// Conecta la app al broker y suscribe tópicos del dispositivo.
  Future<void> connectMqtt(String deviceId) async {
    if (AppConfig.isDemo) return;
    await _mqtt.connect(deviceId: deviceId);
  }

  /// Dispensa comida/agua publicando en `petiot/v1/{deviceId}/cmd` (QoS 1).
  ///
  /// [amount] son gramos (comida) o mililitros (agua) según [target]
  /// (US-301/302).
  Future<void> dispense({
    required String deviceId,
    required String target, // food | water
    required int amount,
  }) async {
    if (AppConfig.isDemo) {
      // Simulación de latencia de red + comando aceptado.
      await Future<void>.delayed(const Duration(milliseconds: 500));
      _demoDispense(target, amount);
      return;
    }
    try {
      await _mqtt.publishDispense(
        deviceId: deviceId,
        target: target,
        amount: amount,
      );
    } on AppException {
      rethrow;
    } catch (e) {
      throw AppException('No se pudo enviar el comando: $e');
    }
  }

  // --------------------------------------------------------------------------
  // Umbrales de alerta configurables (US-604) — `/config/thresholds`.
  // --------------------------------------------------------------------------

  DeviceThresholds _demoThresholds = DeviceThresholds.defaults;
  final StreamController<DeviceThresholds> _demoThresholdsController =
      StreamController<DeviceThresholds>.broadcast();

  /// Stream de umbrales del dispositivo (RTDB o memoria en modo demo).
  Stream<DeviceThresholds> watchThresholds(String deviceId) {
    if (!AppConfig.isDemo) return _rtdb.watchThresholds(deviceId);
    return _demoThresholdsStream();
  }

  Stream<DeviceThresholds> _demoThresholdsStream() async* {
    yield _demoThresholds;
    yield* _demoThresholdsController.stream;
  }

  /// Persiste los umbrales (RTDB o memoria en modo demo).
  Future<void> saveThresholds(
    String deviceId,
    DeviceThresholds thresholds,
  ) async {
    if (AppConfig.isDemo) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      _demoThresholds = thresholds;
      if (!_demoThresholdsController.isClosed) {
        _demoThresholdsController.add(thresholds);
      }
      return;
    }
    try {
      await _rtdb.saveThresholds(deviceId, thresholds);
    } on AppException {
      rethrow;
    } catch (e) {
      throw AppException('No se pudieron guardar los umbrales: $e');
    }
  }

  /// Telemetría en vivo (MQTT) — disponible en modo real.
  Stream<Map<String, dynamic>> get telemetryStream => _mqtt.telemetryStream;

  /// Estado/LWT del ESP32 (MQTT).
  Stream<Map<String, dynamic>> get deviceStatusStream => _mqtt.statusStream;

  /// Estado de conexión de la app al broker.
  Stream<bool> get brokerConnectionStream => _mqtt.connectionStream;

  Future<void> dispose() async {
    _demoTimer?.cancel();
    _demoTimer = null;
    await _demoController.close();
    await _demoThresholdsController.close();
    await _mqtt.disconnect();
  }
}
