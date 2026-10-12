import 'package:flutter/foundation.dart';

import '../../data/models/user_profile.dart';
import '../../data/repositories/auth_repository.dart';

/// Estado de autenticación de la app.
enum AuthStatus { initial, loading, authenticated, unauthenticated }

/// ViewModel de autenticación (login/registro/sesión).
///
/// Las Views solo llaman a estos métodos vía `provider` (MVVM estricto).
class AuthViewModel extends ChangeNotifier {
  AuthViewModel({required AuthRepository authRepository})
      : _repository = authRepository;

  final AuthRepository _repository;

  AuthStatus status = AuthStatus.initial;
  UserProfile? user;
  String? errorMessage;
  bool isBusy = false;

  /// true cuando Firebase no está configurado (datos simulados).
  bool get isDemo => _repository.isDemo;

  /// Primer dispositivo vinculado (null si no hay).
  String? get primaryDeviceId => user?.primaryDeviceId;

  bool get isAuthenticated => status == AuthStatus.authenticated;

  /// Restaura sesión al iniciar la app (o entra en modo demo).
  Future<void> init() async {
    status = AuthStatus.loading;
    notifyListeners();
    try {
      final UserProfile? profile = await _repository.restoreSession();
      if (profile != null) {
        user = profile;
        status = AuthStatus.authenticated;
      } else {
        status = AuthStatus.unauthenticated;
      }
    } catch (e) {
      errorMessage = e.toString();
      status = AuthStatus.unauthenticated;
    }
    notifyListeners();
  }

  /// Inicia sesión. Devuelve true si fue exitoso.
  Future<bool> login(String email, String password) async {
    return _runAuth(() => _repository.signIn(
          email: email,
          password: password,
        ));
  }

  /// Registra un usuario nuevo. Devuelve true si fue exitoso.
  Future<bool> register({
    required String email,
    required String password,
    required String displayName,
  }) {
    return _runAuth(() => _repository.signUp(
          email: email,
          password: password,
          displayName: displayName,
        ));
  }

  Future<bool> _runAuth(Future<UserProfile> Function() action) async {
    isBusy = true;
    errorMessage = null;
    status = AuthStatus.loading;
    notifyListeners();
    try {
      user = await action();
      status = AuthStatus.authenticated;
      return true;
    } catch (e) {
      errorMessage = e.toString();
      status = AuthStatus.unauthenticated;
      return false;
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }

  /// Cierra la sesión.
  Future<void> logout() async {
    isBusy = true;
    notifyListeners();
    try {
      await _repository.signOut();
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      user = null;
      status = AuthStatus.unauthenticated;
      isBusy = false;
      notifyListeners();
    }
  }

  /// Vincula un deviceId a la cuenta (US-103).
  Future<bool> linkDevice(String deviceId) async {
    final UserProfile? current = user;
    if (current == null) return false;
    isBusy = true;
    errorMessage = null;
    notifyListeners();
    try {
      await _repository.linkDevice(current.uid, deviceId);
      user = current.copyWith(
        devices: <String>[...current.devices, deviceId],
      );
      return true;
    } catch (e) {
      errorMessage = e.toString();
      return false;
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }

  /// Guarda el token FCM en RTDB (llamar tras login en modo real).
  Future<void> saveFcmToken(String token) async {
    final UserProfile? current = user;
    if (current == null) return;
    await _repository.saveFcmToken(current.uid, token);
  }
}
