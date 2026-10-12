import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../core/errors/app_exception.dart';

/// Servicio de autenticación con Firebase Auth (email/password).
///
/// Todas las operaciones están protegidas con try/catch y traducen los
/// códigos de error de Firebase a mensajes en español.
///
/// TODO: reemplazar tras flutterfire configure (genera lib/firebase_options.dart
///       y android/app/google-services.json). Hasta entonces, si Firebase no
///       está inicializado, [isAvailable] devuelve false y la app usa modo demo.
class FirebaseAuthService {
  FirebaseAuth get _auth => FirebaseAuth.instance;

  /// true si Firebase.initializeApp() fue exitoso.
  bool get isAvailable => Firebase.apps.isNotEmpty;

  /// Usuario actual (null si no hay sesión).
  User? get currentUser {
    if (!isAvailable) return null;
    try {
      return _auth.currentUser;
    } catch (_) {
      return null;
    }
  }

  /// Escucha cambios de sesión (login/logout).
  Stream<User?> authStateChanges() {
    if (!isAvailable) return const Stream<User?>.empty();
    try {
      return _auth.authStateChanges();
    } catch (_) {
      return const Stream<User?>.empty();
    }
  }

  /// Inicia sesión con email/password.
  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) async {
    _ensureAvailable();
    try {
      return await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw AppException(_mapError(e));
    } catch (e) {
      throw AppException('No se pudo iniciar sesión: $e');
    }
  }

  /// Registra un usuario nuevo y actualiza el displayName.
  Future<UserCredential> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
    _ensureAvailable();
    try {
      final UserCredential cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      await cred.user?.updateDisplayName(displayName.trim());
      return cred;
    } on FirebaseAuthException catch (e) {
      throw AppException(_mapError(e));
    } catch (e) {
      throw AppException('No se pudo crear la cuenta: $e');
    }
  }

  /// Cierra la sesión actual.
  Future<void> signOut() async {
    if (!isAvailable) return;
    try {
      await _auth.signOut();
    } catch (e) {
      throw AppException('No se pudo cerrar la sesión: $e');
    }
  }

  void _ensureAvailable() {
    if (!isAvailable) {
      throw const AppException(
        'Firebase no está configurado. Ejecuta "flutterfire configure".',
      );
    }
  }

  /// Traduce códigos de FirebaseAuthException a mensajes en español.
  String _mapError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'El correo electrónico no es válido.';
      case 'user-disabled':
        return 'Esta cuenta está deshabilitada.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Credenciales incorrectas. Verifica tu correo y contraseña.';
      case 'email-already-in-use':
        return 'Ya existe una cuenta con este correo.';
      case 'weak-password':
        return 'La contraseña es demasiado débil (mínimo 6 caracteres).';
      case 'network-request-failed':
        return 'Sin conexión a internet. Revisa tu red.';
      case 'too-many-requests':
        return 'Demasiados intentos. Inténtalo más tarde.';
      default:
        return e.message ?? 'Error de autenticación (${e.code}).';
    }
  }
}
