import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

import '../../core/errors/app_exception.dart';
import '../models/activity_event.dart';
import '../models/device.dart';
import '../models/device_thresholds.dart';
import '../models/feeding_schedule.dart';
import '../models/user_profile.dart';

/// Servicio de Firebase Realtime Database.
///
/// Paths según `docs/arquitectura.md` §6.1:
/// - `/users/{uid}`
/// - `/devices/{deviceId}/info|state|schedules|events`
///
/// TODO: reemplazar tras flutterfire configure. Hasta entonces, si Firebase
/// no está inicializado, los métodos lanzan [AppException] y la capa de
/// repositorios activa datos simulados (modo demo).
class RtdbService {
  bool get isAvailable => Firebase.apps.isNotEmpty;

  DatabaseReference _ref(String path) =>
      FirebaseDatabase.instance.ref(path);

  void _ensureAvailable() {
    if (!isAvailable) {
      throw const AppException(
        'Firebase RTDB no está configurado. Ejecuta "flutterfire configure".',
      );
    }
  }

  // --------------------------------------------------------------------------
  // Lecturas (streams)
  // --------------------------------------------------------------------------

  /// Stream del nodo completo del dispositivo (info + state).
  Stream<Device> watchDevice(String deviceId) {
    _ensureAvailable();
    try {
      return _ref('devices/$deviceId').onValue.map(
            (DatabaseEvent e) =>
                Device.fromMap(deviceId, _asMap(e.snapshot.value)),
          );
    } catch (e) {
      throw AppException('Error escuchando dispositivo: $e');
    }
  }

  /// Stream solo del estado (`/devices/{id}/state`) — niveles en tiempo real.
  Stream<Map<String, dynamic>> watchDeviceState(String deviceId) {
    _ensureAvailable();
    try {
      return _ref('devices/$deviceId/state').onValue.map(
            (DatabaseEvent e) => _asMap(e.snapshot.value),
          );
    } catch (e) {
      throw AppException('Error escuchando estado: $e');
    }
  }

  /// Stream de horarios ordenados por hora.
  Stream<List<FeedingSchedule>> watchSchedules(String deviceId) {
    _ensureAvailable();
    try {
      return _ref('devices/$deviceId/schedules').onValue.map((DatabaseEvent e) {
        final Map<String, dynamic> map = _asMap(e.snapshot.value);
        final List<FeedingSchedule> list = map.entries
            .map((MapEntry<String, dynamic> en) =>
                FeedingSchedule.fromMap(en.key, _asMap(en.value)))
            .toList()
          ..sort((FeedingSchedule a, FeedingSchedule b) =>
              a.time.compareTo(b.time));
        return list;
      });
    } catch (e) {
      throw AppException('Error escuchando horarios: $e');
    }
  }

  /// Stream de eventos ordenados por timestamp (más recientes primero).
  /// [limit] controla la cantidad máxima leída (retención ≥ 1 mes en servidor).
  Stream<List<ActivityEvent>> watchEvents(String deviceId, {int limit = 200}) {
    _ensureAvailable();
    try {
      return _ref('devices/$deviceId/events')
          .orderByChild('timestamp')
          .limitToLast(limit)
          .onValue
          .map((DatabaseEvent e) {
        final Map<String, dynamic> map = _asMap(e.snapshot.value);
        final List<ActivityEvent> list = map.entries
            .map((MapEntry<String, dynamic> en) =>
                ActivityEvent.fromMap(en.key, _asMap(en.value)))
            .toList()
          ..sort((ActivityEvent a, b) => b.timestamp.compareTo(a.timestamp));
        return list;
      });
    } catch (e) {
      throw AppException('Error escuchando eventos: $e');
    }
  }

  /// Stream de los umbrales de alerta (`/devices/{deviceId}/config/thresholds`).
  Stream<DeviceThresholds> watchThresholds(String deviceId) {
    _ensureAvailable();
    try {
      return _ref('devices/$deviceId/config/thresholds')
          .onValue
          .map((DatabaseEvent e) =>
              DeviceThresholds.fromMap(_asMap(e.snapshot.value)));
    } catch (e) {
      throw AppException('Error escuchando umbrales: $e');
    }
  }

  /// Perfil del usuario `/users/{uid}`.
  Stream<UserProfile> watchUserProfile(String uid) {
    _ensureAvailable();
    try {
      return _ref('users/$uid').onValue.map(
            (DatabaseEvent e) =>
                UserProfile.fromMap(uid, _asMap(e.snapshot.value)),
          );
    } catch (e) {
      throw AppException('Error escuchando perfil: $e');
    }
  }

  // --------------------------------------------------------------------------
  // Lecturas puntuales (una sola vez)
  // --------------------------------------------------------------------------

  /// Lee un nodo una sola vez. Devuelve null si el nodo no existe.
  Future<Map<String, dynamic>?> readMap(String path) async {
    _ensureAvailable();
    try {
      final DataSnapshot snapshot = await _ref(path).get();
      if (!snapshot.exists || snapshot.value == null) return null;
      if (snapshot.value is Map) {
        return Map<String, dynamic>.from(snapshot.value as Map);
      }
      return null;
    } catch (e) {
      throw AppException('Error leyendo $path: $e');
    }
  }

  // --------------------------------------------------------------------------
  // Escrituras
  // --------------------------------------------------------------------------

  /// Crea/actualiza el perfil del usuario en `/users/{uid}`.
  Future<void> saveUserProfile(UserProfile profile) async {
    _ensureAvailable();
    try {
      await _ref('users/${profile.uid}').set(profile.toMap());
    } catch (e) {
      throw AppException('No se pudo guardar el perfil: $e');
    }
  }

  /// Guarda el token FCM en `/users/{uid}/fcmToken` (usado por Cloud Functions).
  Future<void> saveFcmToken(String uid, String token) async {
    _ensureAvailable();
    try {
      await _ref('users/$uid/fcmToken').set(token);
    } catch (e) {
      throw AppException('No se pudo guardar el token de notificaciones: $e');
    }
  }

  /// Vincula un deviceId a la cuenta: `/users/{uid}/devices/{deviceId} = true`.
  Future<void> linkDevice(String uid, String deviceId) async {
    _ensureAvailable();
    try {
      await _ref('users/$uid/devices/$deviceId').set(true);
      await _ref('devices/$deviceId/info/ownerUid').set(uid);
    } catch (e) {
      throw AppException('No se pudo vincular el dispositivo: $e');
    }
  }

  /// Guarda los umbrales de alerta del dispositivo (US-604).
  Future<void> saveThresholds(
    String deviceId,
    DeviceThresholds thresholds,
  ) async {
    _ensureAvailable();
    try {
      await _ref('devices/$deviceId/config/thresholds')
          .set(thresholds.toMap());
    } catch (e) {
      throw AppException('No se pudieron guardar los umbrales: $e');
    }
  }

  /// Crea/actualiza un horario (CRUD).
  Future<void> saveSchedule(String deviceId, FeedingSchedule schedule) async {
    _ensureAvailable();
    try {
      await _ref('devices/$deviceId/schedules/${schedule.scheduleId}')
          .set(schedule.toMap());
    } catch (e) {
      throw AppException('No se pudo guardar el horario: $e');
    }
  }

  /// Elimina un horario.
  Future<void> deleteSchedule(String deviceId, String scheduleId) async {
    _ensureAvailable();
    try {
      await _ref('devices/$deviceId/schedules/$scheduleId').remove();
    } catch (e) {
      throw AppException('No se pudo eliminar el horario: $e');
    }
  }

  /// Registra un evento de actividad con ID autoincremental por timestamp.
  Future<void> appendEvent(String deviceId, ActivityEvent event) async {
    _ensureAvailable();
    try {
      await _ref('devices/$deviceId/events/${event.eventId}')
          .set(event.toMap());
    } catch (e) {
      throw AppException('No se pudo registrar el evento: $e');
    }
  }

  /// Actualización parcial de estado (ej. tras dispensar desde la app).
  Future<void> updateDeviceState(
    String deviceId,
    Map<String, dynamic> partialState,
  ) async {
    _ensureAvailable();
    try {
      await _ref('devices/$deviceId/state').update(partialState);
    } catch (e) {
      throw AppException('No se pudo actualizar el estado: $e');
    }
  }

  // --------------------------------------------------------------------------
  // Helpers
  // --------------------------------------------------------------------------

  static Map<String, dynamic> _asMap(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
}
