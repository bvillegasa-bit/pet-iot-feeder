import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Notificaciones: token FCM (para Cloud Functions) + notificaciones locales.
///
/// El envío de alertas push (nivel bajo) lo realiza Cloud Functions
/// (docs/arquitectura.md §9); esta clase obtiene el token, lo publica
/// mediante callback para guardarlo en RTDB y muestra notificaciones
/// locales en primer plano.
///
/// TODO: reemplazar tras flutterfire configure (Firebase debe estar
///       inicializado antes de llamar a [initialize]).
class NotificationService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  String? _fcmToken;
  bool _initialized = false;

  /// Token FCM actual (null si no disponible / modo demo).
  String? get fcmToken => _fcmToken;

  bool get isInitialized => _initialized;

  /// Inicializa permisos, canal local y obtiene el token FCM.
  /// Devuelve el token para que el caller lo guarde en
  /// `/users/{uid}/fcmToken`.
  Future<String?> initialize() async {
    if (_initialized) return _fcmToken;

    // Canal/ajustes de inicialización para Android.
    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: androidSettings,
      ),
    );

    // Permisos de notificación (Android 13+ / iOS).
    await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    _fcmToken = await FirebaseMessaging.instance.getToken();

    // Notificaciones FCM en primer plano → mostrar como locales.
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final RemoteNotification? notification = message.notification;
      if (notification != null) {
        unawaited(showLocalNotification(
          title: notification.title ?? 'PET-IoT Feeder',
          body: notification.body ?? '',
        ));
      }
    });

    _initialized = true;
    return _fcmToken;
  }

  /// Muestra una notificación local inmediata (alertas/eventos de la app).
  Future<void> showLocalNotification({
    required String title,
    required String body,
  }) async {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
      'petiot_alerts',
      'Alertas PET-IoT',
      channelDescription:
          'Alertas de nivel bajo, dispensaciones y eventos del dispensador',
      importance: Importance.high,
      priority: Priority.high,
    );
    await _plugin.show(
      id: DateTime.now().millisecondsSinceEpoch.remainder(100000),
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(android: androidDetails),
    );
  }

  /// Limpieza (opcional).
  Future<void> dispose() async {
    // Los streams de FCM se gestionan a nivel de app; nada que liberar.
  }
}
