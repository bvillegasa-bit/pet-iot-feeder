import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

import '../../core/constants/app_config.dart';
import '../../core/errors/app_exception.dart';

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
/// TODO: reemplazar host/credenciales tras definir el broker definitivo
///       (EMQX Cloud / HiveMQ) — ver AppConfig.mqttHost/mqttUsername.
class MqttService {
  MqttServerClient? _client;
  String? _deviceId;

  final StreamController<Map<String, dynamic>> _telemetryController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _statusController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<bool> _connectionController =
      StreamController<bool>.broadcast();

  /// Telemetría recibida del ESP32 (payload JSON del tópico `telemetry`).
  Stream<Map<String, dynamic>> get telemetryStream =>
      _telemetryController.stream;

  /// Estado/LWT recibido del ESP32 (tópico `status`).
  Stream<Map<String, dynamic>> get statusStream => _statusController.stream;

  /// true/false según conexión con el broker.
  Stream<bool> get connectionStream => _connectionController.stream;

  bool get isConnected =>
      _client?.connectionStatus?.state == MqttConnectionState.connected;

  String cmdTopic(String deviceId) => 'petiot/v1/$deviceId/cmd';
  String telemetryTopic(String deviceId) => 'petiot/v1/$deviceId/telemetry';
  String statusTopic(String deviceId) => 'petiot/v1/$deviceId/status';

  /// Conecta al broker con LWT y se suscribe a `telemetry` y `status`.
  Future<void> connect({required String deviceId}) async {
    if (isConnected && _deviceId == deviceId) return;
    await disconnect();

    _deviceId = deviceId;
    final String clientId =
        'app_${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}';

    final MqttServerClient client = MqttServerClient.withPort(
      AppConfig.mqttHost,
      clientId,
      AppConfig.mqttPort,
    );
    client.logging(on: false);
    client.keepAlivePeriod = 20;
    client.autoReconnect = true;
    client.resubscribeOnAutoReconnect = true;
    client.onConnected = () => _connectionController.add(true);
    client.onDisconnected = () => _connectionController.add(false);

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
      _connectionController.add(false);
      throw AppException('Broker MQTT no disponible: $e');
    } on SocketException catch (e) {
      _connectionController.add(false);
      throw AppException('Error de red con el broker MQTT: ${e.message}');
    } catch (e) {
      _connectionController.add(false);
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

  /// Publica un comando de dispensación en `.../cmd` (JSON, QoS 1).
  ///
  /// Payload publicado:
  /// ```json
  /// {"action":"dispense_food","portions":1,
  ///  "type":"dispense","target":"food","amount":50,
  ///  "cmdId":"c_...","ts":1759766400000}
  /// ```
  /// `action/portions` es el contrato solicitado por la app; `type/target/
  /// amount` se incluyen por compatibilidad con `docs/arquitectura.md` §5.
  Future<void> publishDispense({
    required String deviceId,
    required String target, // food | water
    int portions = 1,
    int amount = 50, // gramos o mililitros
  }) async {
    final bool isFood = target == 'food';
    await publishJson(
      deviceId: deviceId,
      topicSuffix: 'cmd',
      payload: <String, dynamic>{
        'action': isFood ? 'dispense_food' : 'dispense_water',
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
    final MqttClient client = _client!;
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

  /// Desconexión limpia del broker.
  Future<void> disconnect() async {
    final MqttServerClient? client = _client;
    _client = null;
    if (client == null) return;
    try {
      if (client.connectionStatus?.state == MqttConnectionState.connected) {
        client.disconnect();
      }
    } catch (_) {
      // Ya desconectado: no hay nada que hacer.
    }
  }
}
