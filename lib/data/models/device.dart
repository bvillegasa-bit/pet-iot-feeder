/// Modelo de dispositivo según `docs/arquitectura.md` (paths RTDB).
///
/// Estructura RTDB:
/// ```json
/// /devices/{deviceId}/info   { name, model, fw, registeredAt, ownerUid }
/// /devices/{deviceId}/state  { foodLevel, waterLevel, foodWeight_g,
///                              waterDist_cm, status, lastSeen, online }
/// ```
class Device {
  const Device({
    required this.deviceId,
    this.name = 'PET Feeder',
    this.model = 'pet-iot-feeder',
    this.fw = 'v1.0.0',
    this.ownerUid = '',
    this.registeredAt = 0,
    this.foodLevel = 0,
    this.waterLevel = 0,
    this.foodWeightG = 0,
    this.waterDistCm = 0,
    this.status = 'idle',
    this.lastSeen = 0,
    this.online = false,
  });

  final String deviceId;

  // info
  final String name;
  final String model;
  final String fw;
  final String ownerUid;
  final int registeredAt;

  // state
  final int foodLevel; // %
  final int waterLevel; // %
  final int foodWeightG; // gramos
  final double waterDistCm; // centímetros
  final String status; // idle|dispensing|error|low
  final int lastSeen; // epoch ms
  final bool online;

  bool get isLow =>
      foodLevel < 15 || waterLevel < 15 || status == 'low';

  Device copyWith({
    int? foodLevel,
    int? waterLevel,
    int? foodWeightG,
    double? waterDistCm,
    String? status,
    int? lastSeen,
    bool? online,
  }) {
    return Device(
      deviceId: deviceId,
      name: name,
      model: model,
      fw: fw,
      ownerUid: ownerUid,
      registeredAt: registeredAt,
      foodLevel: foodLevel ?? this.foodLevel,
      waterLevel: waterLevel ?? this.waterLevel,
      foodWeightG: foodWeightG ?? this.foodWeightG,
      waterDistCm: waterDistCm ?? this.waterDistCm,
      status: status ?? this.status,
      lastSeen: lastSeen ?? this.lastSeen,
      online: online ?? this.online,
    );
  }

  /// Parsea el nodo combinado `info` + `state` de RTDB.
  factory Device.fromMap(String deviceId, Map<String, dynamic>? map) {
    final Map<String, dynamic> m = map ?? <String, dynamic>{};
    final Map<String, dynamic> info = _asMap(m['info']);
    final Map<String, dynamic> state = _asMap(m['state']);
    return Device(
      deviceId: deviceId,
      name: (info['name'] ?? 'PET Feeder') as String,
      model: (info['model'] ?? 'pet-iot-feeder') as String,
      fw: (info['fw'] ?? 'v1.0.0') as String,
      ownerUid: (info['ownerUid'] ?? '') as String,
      registeredAt: _asInt(info['registeredAt']),
      foodLevel: _asInt(state['foodLevel']),
      waterLevel: _asInt(state['waterLevel']),
      foodWeightG: _asInt(state['foodWeight_g']),
      waterDistCm: _asDouble(state['waterDist_cm']),
      status: (state['status'] ?? 'idle') as String,
      lastSeen: _asInt(state['lastSeen']),
      online: state['online'] == true,
    );
  }

  Map<String, dynamic> toInfoMap() => <String, dynamic>{
        'name': name,
        'model': model,
        'fw': fw,
        'registeredAt': registeredAt,
        'ownerUid': ownerUid,
      };

  Map<String, dynamic> toStateMap() => <String, dynamic>{
        'foodLevel': foodLevel,
        'waterLevel': waterLevel,
        'foodWeight_g': foodWeightG,
        'waterDist_cm': waterDistCm,
        'status': status,
        'lastSeen': lastSeen,
        'online': online,
      };

  static Map<String, dynamic> _asMap(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

  static int _asInt(dynamic v) =>
      v is num ? v.toInt() : int.tryParse('$v') ?? 0;

  static double _asDouble(dynamic v) =>
      v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
}
