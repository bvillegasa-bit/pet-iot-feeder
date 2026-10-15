import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

import '../../core/constants/app_config.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/dispense_helper.dart';

/// Cliente MQTT de la app (ADR-002: comunicación híbrida MQTT + RTDB).
///
/// Tópicos (docs/arquitectura.md §5):
/// - `petiot/v1/{deviceId}/cmd`       App → ESP32  (comandos, QoS 1)
/// - `petiot/v1/{deviceId}/telemetry` ESP32 → App  (telemetría)
/// - `petiot/v1/{deviceId}/status`    ESP32 → App  (estado + LWT del ESP32)
///
/// La app además publica su propio **LWT** en
/// `petiot/v1/{deviceId}/app-status` para que el firmware sepa cuándo la
/// app se desconecta (el LWT sobre `status` corresponde al ESP32).
///
/// **US-801:** reconexión automática con *backoff* exponencial (1s → 30s).
/// **US-802:** todos los comandos se publican con **QoS 1**.
class MqttService {
  MqttServerClient? _client;
  String? _deviceId;

  /// El usuario/repositorio quiere mantener la conexión (activa reconexión).
  bool _wantConnected = false;
  bool _disposed = false;
  int _reconnectAttempt = 0;
  Timer? _reconnectTimer;

  static const Duration _baseBackoff = Duration(seconds: 1);
  static const Duration _maxBackoff = Duration(seconds: 30);

  final StreamController<Map<String, dynamic>> _telemetryController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _statusController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<bool> _connectionController =
      StreamController<bool>.broadcast();

  /// Último estado conocido de conexión al broker.
  bool _lastConnectionState = false;

  /// Telemetría recibida del ESP32 (payload JSON del tópico `telemetry`).
  Stream<Map<String, dynamic>> get telemetryStream =>
      _telemetryController.stream;

  /// Estado/LWT recibido del ESP32 (tópico `status`).
  Stream<Map<String, dynamic>> get statusStream => _statusController.stream;

  /// true/false según conexión con el broker.
  Stream<bool> get connectionStream => _connectionController.stream;

  /// Último valor emitido por [connectionStream] (para renderizar sin esperar).
  bool get lastConnectionState => _lastConnectionState;

  bool get isConnected =>
      _client?.connectionStatus?.state == MqttConnectionState.connected;

  String cmdTopic(String deviceId) => 'petiot/v1/$deviceId/cmd';
  String telemetryTopic(String deviceId) => 'petiot/v1/$deviceId/telemetry';
  String statusTopic(String deviceId) => 'petiot/v1/$deviceId/status';

  /// Conecta al broker con LWT y se suscribe a `telemetry` y `status`.
  ///
  /// Si la primera conexión falla, la reconexión exponencial queda agendada
  /// (la excepción se propaga para que la UI muestre el error una vez).
  Future<void> connect({required String deviceId}) async {
    _deviceId = deviceId;
    _wantConnected = true;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    if (isConnected && _deviceId == deviceId) return;

    await _teardown();
    try {
      await _open(deviceId);
      _reconnectAttempt = 0;
    } catch (e) {
      _emitConnection(false);
      _scheduleReconnect();
      rethrow;
    }
  }

  /// Abre un cliente nuevo y espera la conexión (uso interno + reconexión).
  Future<void> _open(String deviceId) async {
    if (_disposed) return;

    final String clientId =
        'app_${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}';

    final MqttServerClient client = MqttServerClient.withPort(
      AppConfig.mqttHost,
      clientId,
      AppConfig.mqttPort,
    );
    client.logging(on: false);
    client.keepAlivePeriod = 20;
    // La reconexión se gestiona aquí con backoff exponencial (no delegamos).
    client.autoReconnect = false;
    client.resubscribeOnAutoReconnect = true;
    client.onConnected = () {
      _reconnectAttempt = 0;
      _emitConnection(true);
    };
    client.onDisconnected = () {
      _emitConnection(false);
      _scheduleReconnect();
    };

    // --- LWT de la app: se publica si cae la conexión inesperadamente. ---
    final String willPayload = jsonEncode(<String, dynamic>{
      'online': false,
      'lastSeen': DateTime.now().millisecondsSinceEpoch,
      'by': 'app',
    });
    final MqttConnectMessage connectMessage = MqttConnectMessage()
        .withClientIdentifier(clientId)
        .withWillTopic('petiot/v1/$deviceId/app-status')
        .withWillMessage(willPayload)
        .withWillQos(MqttQos.atLeastOnce)
        .withWillRetain()
        .startClean()
        .authenticateAs(
          AppConfig.mqttUsername,
          AppConfig.mqttPassword,
        );
    client.connectionMessage = connectMessage;

    _client = client;

    try {
      final MqttClientConnectionStatus? status = await client.connect();
      if (status == null ||
          status.state != MqttConnectionState.connected) {
        throw AppException(
          'No se pudo conectar al broker MQTT (${status?.state}).',
        );
      }
    } on NoConnectionException catch (e) {
      _emitConnection(false);
      throw AppException('Broker MQTT no disponible: $e');
    } on SocketException catch (e) {
      _emitConnection(false);
      throw AppException('Error de red con el broker MQTT: ${e.message}');
    } catch (e) {
      _emitConnection(false);
      throw AppException('Error MQTT: $e');
    }

    // Suscripción a telemetría y estado (QoS 1, según arquitectura).
    client.subscribe(telemetryTopic(deviceId), MqttQos.atLeastOnce);
    client.subscribe(statusTopic(deviceId), MqttQos.atLeastOnce);

    client.updates?.listen(
      _onMessage,
      onError: (Object e) {
        // Silencio: el stream de conexión notifica el estado.
      },
    );
    _emitConnection(true);
  }

  /// Agenda un intento de reconexión con backoff exponencial (1s→30s).
  void _scheduleReconnect() {
    if (_disposed || !_wantConnected || _deviceId == null) return;
    if (_reconnectTimer?.isActive ?? false) return;

    final int attempt = _reconnectAttempt.clamp(0, 6);
    final int ms = (_baseBackoff.inMilliseconds * (1 << attempt))
        .clamp(_baseBackoff.inMilliseconds, _maxBackoff.inMilliseconds);
    _reconnectAttempt++;

    _reconnectTimer = Timer(Duration(milliseconds: ms), () async {
      _reconnectTimer = null;
      if (_disposed || !_wantConnected || isConnected) return;
      try {
        await _teardown();
        await _open(_deviceId!);
      } catch (_) {
        // Se reintenta con el siguiente backoff.
        _scheduleReconnect();
      }
    });
  }

  void _emitConnection(bool connected) {
    _lastConnectionState = connected;
    if (!_connectionController.isClosed) _connectionController.add(connected);
  }

  void _onMessage(List<MqttReceivedMessage<MqttMessage>> messages) {
    for (final MqttReceivedMessage<MqttMessage> message in messages) {
      final MqttPublishMessage publish =
          message.payload as MqttPublishMessage;
      final String raw =
          MqttPublishPayload.bytesToStringAsString(publish.payload.message);
      try {
        final dynamic decoded = jsonDecode(raw);
        if (decoded is! Map<String, dynamic>) continue;
        final String topic = message.topic;
        if (topic.endsWith('/telemetry')) {
          _telemetryController.add(decoded);
        } else if (topic.endsWith('/status')) {
          _statusController.add(decoded);
        }
      } catch (_) {
        // Payload no JSON: se ignora (solo JSON es contrato del proyecto).
      }
    }
  }

  /// Publica un comando de dispensación en `.../cmd` (JSON, **QoS 1**).
  ///
  /// US-301/302: la cantidad configurable se envía como `grams` (comida) o
  /// `ml` (agua). Se incluye también `portions` (mapeo porción) y los campos
  /// `type/target/amount` por compatibilidad con `docs/arquitectura.md` §5.
  ///
  /// Payload comida:
  /// ```json
  /// {"action":"dispense_food","grams":120,"portions":2,
  ///  "type":"dispense","target":"food","amount":120,
  ///  "cmdId":"c_...","ts":1759766400000}
  /// ```
  Future<void> publishDispense({
    required String deviceId,
    required String target, // food | water
    required int amount, // gramos o mililitros
  }) async {
    final bool isFood = target == 'food';
    final int portions =
        isFood ? DispenseHelper.foodPortions(amount) : DispenseHelper.waterPortions(amount);

    await publishJson(
      deviceId: deviceId,
      topicSuffix: 'cmd',
      payload: <String, dynamic>{
        'action': isFood ? 'dispense_food' : 'dispense_water',
        if (isFood) 'grams': amount else 'ml': amount,
        'portions': portions,
        'type': 'dispense',
        'target': target,
        'amount': amount,
        'cmdId': 'c_${DateTime.now().millisecondsSinceEpoch}',
        'ts': DateTime.now().millisecondsSinceEpoch,
      },
    );
  }

  /// Publica cualquier JSON en `petiot/v1/{deviceId}/{topicSuffix}` (QoS 1).
  Future<void> publishJson({
    required String deviceId,
    required String topicSuffix,
    required Map<String, dynamic> payload,
  }) async {
    if (!isConnected || _deviceId != deviceId) {
      await connect(deviceId: deviceId);
    }
    final MqttClient? client = _client;
    if (client == null || !isConnected) {
      throw const AppException('MQTT no conectado: comando no enviado.');
    }
    try {
      final MqttClientPayloadBuilder builder = MqttClientPayloadBuilder();
      builder.addString(jsonEncode(payload));
      client.publishMessage(
        'petiot/v1/$deviceId/$topicSuffix',
        MqttQos.atLeastOnce,
        builder.payload!,
      );
    } catch (e) {
      throw AppException('No se pudo publicar el comando MQTT: $e');
    }
  }

  Future<void> _teardown() async {
    final MqttServerClient? client = _client;
    _client = null;
    if (client == null) return;
    try {
      client.onConnected = null;
      client.onDisconnected = null;
      if (client.connectionStatus?.state == MqttConnectionState.connected) {
        client.disconnect();
      }
    } catch (_) {
      // Ya desconectado: no hay nada que hacer.
    }
  }

  /// Desconexión limpia del broker (detiene la reconexión automática).
  Future<void> disconnect() async {
    _wantConnected = false;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _reconnectAttempt = 0;
    await _teardown();
    _emitConnection(false);
  }

  /// Cierra recursos (llamar en tests o al destruir la app).
  Future<void> dispose() async {
    _disposed = true;
    await disconnect();
    await _telemetryController.close();
    await _statusController.close();
    await _connectionController.close();
  }
}
