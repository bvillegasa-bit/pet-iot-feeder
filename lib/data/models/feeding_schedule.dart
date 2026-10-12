/// Horario de dispensación (RTDB `/devices/{deviceId}/schedules/{id}`).
///
/// La ejecución del horario ocurre **localmente en el ESP32** (ADR-003);
/// la app solo crea/edita/consulta y sincroniza el nodo en RTDB.
class FeedingSchedule {
  FeedingSchedule({
    required this.scheduleId,
    required this.time, // "07:00" (hora local del ESP32, NTP)
    this.target = 'both', // both|food|water
    this.foodAmountG = 50,
    this.waterAmountMl = 50,
    this.days = const [1, 2, 3, 4, 5, 6, 7], // 1=Lun ... 7=Dom
    this.enabled = true,
    this.createdAt = 0,
    this.updatedAt = 0,
  });

  final String scheduleId;
  final String time;
  final String target;
  final int foodAmountG;
  final int waterAmountMl;
  final List<int> days;
  final bool enabled;
  final int createdAt;
  final int updatedAt;

  /// Etiqueta del target en español.
  String get targetLabel {
    switch (target) {
      case 'food':
        return 'Solo comida';
      case 'water':
        return 'Solo agua';
      default:
        return 'Comida y agua';
    }
  }

  /// Días seleccionados en texto corto (L, M, X, J, V, S, D).
  String get daysLabel {
    const List<String> names = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
    final StringBuffer sb = StringBuffer();
    for (final int d in days) {
      if (d >= 1 && d <= 7) sb.write(names[d - 1]);
    }
    return sb.isEmpty ? '—' : sb.toString();
  }

  FeedingSchedule copyWith({
    String? time,
    String? target,
    int? foodAmountG,
    int? waterAmountMl,
    List<int>? days,
    bool? enabled,
    int? createdAt,
    int? updatedAt,
  }) {
    return FeedingSchedule(
      scheduleId: scheduleId,
      time: time ?? this.time,
      target: target ?? this.target,
      foodAmountG: foodAmountG ?? this.foodAmountG,
      waterAmountMl: waterAmountMl ?? this.waterAmountMl,
      days: days ?? this.days,
      enabled: enabled ?? this.enabled,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory FeedingSchedule.fromMap(
    String scheduleId,
    Map<String, dynamic>? map,
  ) {
    final Map<String, dynamic> m = map ?? <String, dynamic>{};
    return FeedingSchedule(
      scheduleId: scheduleId,
      time: (m['time'] ?? '07:00') as String,
      target: (m['target'] ?? 'both') as String,
      foodAmountG: _asInt(m['foodAmount_g'], fallback: 50),
      waterAmountMl: _asInt(m['waterAmount_ml'], fallback: 50),
      days: (m['days'] is List)
          ? (m['days'] as List).map((dynamic e) => _asInt(e)).toList()
          : <int>[1, 2, 3, 4, 5, 6, 7],
      enabled: m['enabled'] != false,
      createdAt: _asInt(m['createdAt']),
      updatedAt: _asInt(m['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'enabled': enabled,
        'time': time,
        'target': target,
        'foodAmount_g': foodAmountG,
        'waterAmount_ml': waterAmountMl,
        'days': days,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
      };

  static int _asInt(dynamic v, {int fallback = 0}) =>
      v is num ? v.toInt() : int.tryParse('$v') ?? fallback;
}
