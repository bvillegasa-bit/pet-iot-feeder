/// Umbrales de alerta configurables por dispositivo (US-604/US-605).
///
/// Se persisten en RTDB en `/devices/{deviceId}/config/thresholds` y son
/// consumidos por las Cloud Functions para decidir cuándo notificar.
class DeviceThresholds {
  const DeviceThresholds({
    this.food = defaultFood,
    this.water = defaultWater,
    this.cooldownMinutes = defaultCooldownMinutes,
  });

  /// Umbrales por defecto (coinciden con `functions/src/config.ts`).
  static const int defaultFood = 15;
  static const int defaultWater = 15;
  static const int defaultCooldownMinutes = 30;

  /// Límites del formulario.
  static const int minLevel = 5;
  static const int maxLevel = 90;
  static const int minCooldown = 0;
  static const int maxCooldown = 360;
  static const int cooldownStep = 5;

  /// % mínimo de comida antes de alertar.
  final int food;

  /// % mínimo de agua antes de alertar.
  final int water;

  /// Minutos de espera entre reenvíos de la misma alerta (anti-spam).
  final int cooldownMinutes;

  static const DeviceThresholds defaults = DeviceThresholds();

  DeviceThresholds copyWith({
    int? food,
    int? water,
    int? cooldownMinutes,
  }) {
    return DeviceThresholds(
      food: food ?? this.food,
      water: water ?? this.water,
      cooldownMinutes: cooldownMinutes ?? this.cooldownMinutes,
    );
  }

  factory DeviceThresholds.fromMap(Map<String, dynamic>? map) {
    final Map<String, dynamic> m = map ?? <String, dynamic>{};
    return DeviceThresholds(
      food: _clamp(_asInt(m['food']), minLevel, maxLevel, defaultFood),
      water: _clamp(_asInt(m['water']), minLevel, maxLevel, defaultWater),
      cooldownMinutes: _asInt(m['cooldownMinutes']) > 0
          ? _asInt(m['cooldownMinutes'])
          : defaultCooldownMinutes,
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'food': food,
        'water': water,
        'cooldownMinutes': cooldownMinutes,
      };

  static int _asInt(dynamic v) =>
      v is num ? v.toInt() : int.tryParse('$v') ?? 0;

  static int _clamp(int value, int min, int max, int fallback) {
    if (value <= 0) return fallback;
    if (value < min) return min;
    if (value > max) return max;
    return value;
  }

  @override
  bool operator ==(Object other) =>
      other is DeviceThresholds &&
      other.food == food &&
      other.water == water &&
      other.cooldownMinutes == cooldownMinutes;

  @override
  int get hashCode => Object.hash(food, water, cooldownMinutes);
}
