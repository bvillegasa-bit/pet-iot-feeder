/// Evento de actividad registrado en RTDB `/devices/{deviceId}/events/{eventId}`.
///
/// Tipos: dispense_food|dispense_water|manual_dispense|low_food|low_water|
///        error|state_change
/// Origen: local_schedule|manual_app|manual_button|system
class ActivityEvent {
  const ActivityEvent({
    required this.eventId,
    required this.type,
    required this.origin,
    required this.timestamp,
    this.amountG = 0,
    this.amountMl = 0,
    this.detail = '',
    this.success = true,
  });

  final String eventId;
  final String type;
  final String origin;
  final int timestamp; // epoch ms UTC
  final int amountG;
  final int amountMl;
  final String detail;
  final bool success;

  bool get isAlert =>
      type == 'low_food' || type == 'low_water' || type == 'error';

  bool get isManual => origin == 'manual_app' || origin == 'manual_button';

  /// Etiqueta en español del tipo de evento.
  String get typeLabel {
    switch (type) {
      case 'dispense_food':
        return 'Dispensó comida';
      case 'dispense_water':
        return 'Dispensó agua';
      case 'manual_dispense':
        return 'Dispensación manual';
      case 'low_food':
        return 'Comida baja';
      case 'low_water':
        return 'Agua baja';
      case 'error':
        return 'Error del dispositivo';
      case 'state_change':
        return 'Cambio de estado';
      default:
        return type;
    }
  }

  /// Origen en español.
  String get originLabel {
    switch (origin) {
      case 'local_schedule':
        return 'Horario programado';
      case 'manual_app':
        return 'Desde la app';
      case 'manual_button':
        return 'Botón físico';
      case 'system':
      default:
        return 'Sistema';
    }
  }

  /// Cantidad dispensada legible ("50 g" / "50 ml" / "—").
  String get amountLabel {
    if (amountG > 0) return '$amountG g';
    if (amountMl > 0) return '$amountMl ml';
    return '—';
  }

  factory ActivityEvent.fromMap(
    String eventId,
    Map<String, dynamic>? map,
  ) {
    final Map<String, dynamic> m = map ?? <String, dynamic>{};
    return ActivityEvent(
      eventId: eventId,
      type: (m['type'] ?? 'state_change') as String,
      origin: (m['origin'] ?? 'system') as String,
      timestamp: _asInt(m['timestamp']),
      amountG: _asInt(m['amount_g']),
      amountMl: _asInt(m['amount_ml']),
      detail: (m['detail'] ?? '') as String,
      success: m['success'] != false,
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'type': type,
        'origin': origin,
        'timestamp': timestamp,
        'amount_g': amountG,
        'amount_ml': amountMl,
        'detail': detail,
        'success': success,
      };

  static int _asInt(dynamic v) =>
      v is num ? v.toInt() : int.tryParse('$v') ?? 0;
}
