import 'package:firebase_auth/firebase_auth.dart';

import '../../core/constants/app_config.dart';
import '../../core/constants/app_strings.dart';
import '../../core/errors/app_exception.dart';
import '../models/user_profile.dart';
import '../services/firebase_auth_service.dart';
import '../services/rtdb_service.dart';

/// Repositorio de autenticación: une Firebase Auth + perfil en RTDB.
///
/// En **modo demo** (Firebase no configurado) devuelve un usuario simulado
/// para que la app sea navegable sin backend.
class AuthRepository {
  AuthRepository({
    required FirebaseAuthService authService,
    required RtdbService rtdbService,
  })  : _auth = authService,
        _rtdb = rtdbService;

  final FirebaseAuthService _auth;
  final RtdbService _rtdb;

  /// Usuario simulado del modo demo.
  static final UserProfile demoUser = UserProfile(
    uid: 'demo-uid',
    email: AppStrings.demoUserEmail,
    displayName: AppStrings.demoUserName,
    devices: <String>[AppConfig.demoDeviceId],
  );

  bool get isDemo => AppConfig.isDemo;

  /// Devuelve el perfil del usuario autenticado (o null).
  Future<UserProfile?> restoreSession() async {
    if (isDemo) return demoUser;
    final User? user = _auth.currentUser;
    if (user == null) return null;
    return _loadOrCreateProfile(user);
  }

  /// Inicia sesión y devuelve el perfil.
  Future<UserProfile> signIn({
    required String email,
    required String password,
  }) async {
    if (isDemo) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      return demoUser;
    }
    final UserCredential cred = await _auth.signIn(
      email: email,
      password: password,
    );
    final User? user = cred.user;
    if (user == null) throw const AppException('Usuario no encontrado.');
    return _loadOrCreateProfile(user);
  }

  /// Registra un usuario nuevo, guarda su perfil en RTDB y lo devuelve.
  Future<UserProfile> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
    if (isDemo) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      return demoUser;
    }
    final UserCredential cred = await _auth.signUp(
      email: email,
      password: password,
      displayName: displayName,
    );
    final User? user = cred.user;
    if (user == null) throw const AppException('No se pudo crear la cuenta.');

    final UserProfile profile = UserProfile(
      uid: user.uid,
      email: user.email ?? email,
      displayName: displayName,
      devices: <String>[],
    );
    // TODO: reemplazar tras flutterfire configure (requiere RTDB operativo).
    try {
      await _rtdb.saveUserProfile(profile);
    } catch (_) {
      // El perfil en RTDB es secundario: el login ya fue exitoso.
    }
    return profile;
  }

  /// Cierra sesión.
  Future<void> signOut() async {
    if (isDemo) return;
    await _auth.signOut();
  }

  /// Guarda el token FCM en `/users/{uid}/fcmToken`.
  Future<void> saveFcmToken(String uid, String token) async {
    if (isDemo) return;
    try {
      await _rtdb.saveFcmToken(uid, token);
    } catch (_) {
      // No bloquea la app si RTDB falla.
    }
  }

  /// Vincula un dispositivo a la cuenta (US-103).
  Future<void> linkDevice(String uid, String deviceId) async {
    if (isDemo) return;
    await _rtdb.linkDevice(uid, deviceId);
  }

  /// Carga el perfil desde RTDB; si no existe, lo crea con los datos de Auth.
  Future<UserProfile> _loadOrCreateProfile(User user) async {
    if (!_rtdb.isAvailable) {
      // RTDB no operativo: perfil mínimo desde Auth.
      return UserProfile(
        uid: user.uid,
        email: user.email ?? '',
        displayName: user.displayName ?? '',
      );
    }
    try {
      final Map<String, dynamic>? map =
          await _rtdb.readMap('users/${user.uid}');
      if (map != null) {
        return UserProfile.fromMap(user.uid, map);
      }
      final UserProfile created = UserProfile(
        uid: user.uid,
        email: user.email ?? '',
        displayName: user.displayName ?? '',
      );
      await _rtdb.saveUserProfile(created);
      return created;
    } catch (e) {
      // Degradación: sesión activa sin perfil completo.
      return UserProfile(
        uid: user.uid,
        email: user.email ?? '',
        displayName: user.displayName ?? '',
      );
    }
  }
}
