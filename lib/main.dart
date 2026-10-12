import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app.dart';
import 'core/constants/app_config.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/device_repository.dart';
import 'data/repositories/history_repository.dart';
import 'data/repositories/schedule_repository.dart';
import 'data/services/firebase_auth_service.dart';
import 'data/services/mqtt_service.dart';
import 'data/services/notification_service.dart';
import 'data/services/rtdb_service.dart';
import 'ui/viewmodels/auth_viewmodel.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Símbolos de fecha en español (para intl: 'dd/MM/yyyy HH:mm', meses).
  try {
    await initializeDateFormatting('es');
  } catch (e) {
    debugPrint('No se pudieron cargar símbolos de fecha es: $e');
  }

  // -------------------------------------------------------------------------
  // Firebase
  // -------------------------------------------------------------------------
  // TODO: reemplazar tras `flutterfire configure`, que genera
  // lib/firebase_options.dart y android/app/google-services.json:
  //
  //   await Firebase.initializeApp(
  //     options: DefaultFirebaseOptions.currentPlatform,
  //   );
  //
  // Mientras tanto, si Firebase no puede inicializarse, la app entra en
  // MODO DEMO (datos simulados, banner "Modo demo").
  try {
    await Firebase.initializeApp();
    AppConfig.isDemo = false;
  } catch (e) {
    debugPrint('⚠ Firebase no inicializado → MODO DEMO. Detalle: $e');
    debugPrint(
      '   Configúralo con: dart pub global activate flutterfire_cli '
      '&& flutterfire configure (ver docs/setup-firebase.md).',
    );
    AppConfig.isDemo = true;
  }

  // -------------------------------------------------------------------------
  // Capa de datos: servicios + repositorios (MVVM)
  // -------------------------------------------------------------------------
  final FirebaseAuthService authService = FirebaseAuthService();
  final RtdbService rtdbService = RtdbService();
  final MqttService mqttService = MqttService();
  final NotificationService notificationService = NotificationService();

  final AuthRepository authRepository = AuthRepository(
    authService: authService,
    rtdbService: rtdbService,
  );
  final DeviceRepository deviceRepository = DeviceRepository(
    rtdbService: rtdbService,
    mqttService: mqttService,
  );
  final ScheduleRepository scheduleRepository = ScheduleRepository(
    rtdbService: rtdbService,
  );
  final HistoryRepository historyRepository = HistoryRepository(
    rtdbService: rtdbService,
  );

  // -------------------------------------------------------------------------
  // ViewModel de auth: restaura sesión (o entra en modo demo) antes de runApp
  // -------------------------------------------------------------------------
  final AuthViewModel authViewModel = AuthViewModel(
    authRepository: authRepository,
  );
  await authViewModel.init();

  // Token FCM → guardado en /users/{uid}/fcmToken (solo modo real).
  if (!AppConfig.isDemo && authViewModel.user != null) {
    try {
      final String? token = await notificationService.initialize();
      if (token != null) {
        await authViewModel.saveFcmToken(token);
      }
    } catch (e) {
      debugPrint('No se pudo inicializar notificaciones: $e');
    }
  }

  runApp(PetIotFeederApp(
    authViewModel: authViewModel,
    deviceRepository: deviceRepository,
    scheduleRepository: scheduleRepository,
    historyRepository: historyRepository,
  ));
}
