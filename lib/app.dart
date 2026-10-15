import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/constants/app_routes.dart';
import 'core/constants/app_strings.dart';
import 'core/theme/app_theme.dart';
import 'data/repositories/device_repository.dart';
import 'data/repositories/history_repository.dart';
import 'data/repositories/schedule_repository.dart';
import 'ui/viewmodels/auth_viewmodel.dart';
import 'ui/viewmodels/dashboard_viewmodel.dart';
import 'ui/viewmodels/history_viewmodel.dart';
import 'ui/viewmodels/schedule_viewmodel.dart';
import 'ui/viewmodels/thresholds_viewmodel.dart';
import 'ui/views/auth/login_screen.dart';
import 'ui/views/auth/register_screen.dart';
import 'ui/views/home/home_screen.dart';
import 'ui/views/schedule/schedule_edit_screen.dart';
import 'ui/views/settings/thresholds_screen.dart';
import 'ui/views/splash/splash_screen.dart';

/// Raíz de la app: MultiProvider (MVVM) + MaterialApp con rutas named.
///
/// Las Views nunca tocan servicios/repositorios directamente: solo llaman
/// a los ViewModels (`ChangeNotifier`) vía `provider` (ADR-004).
class PetIotFeederApp extends StatelessWidget {
  const PetIotFeederApp({
    super.key,
    required this.authViewModel,
    required this.deviceRepository,
    required this.scheduleRepository,
    required this.historyRepository,
  });

  final AuthViewModel authViewModel;
  final DeviceRepository deviceRepository;
  final ScheduleRepository scheduleRepository;
  final HistoryRepository historyRepository;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthViewModel>.value(value: authViewModel),
        ChangeNotifierProvider<DashboardViewModel>(
          create: (_) => DashboardViewModel(
            deviceRepository: deviceRepository,
          ),
        ),
        ChangeNotifierProvider<ScheduleViewModel>(
          create: (_) => ScheduleViewModel(repository: scheduleRepository),
        ),
        ChangeNotifierProvider<HistoryViewModel>(
          create: (_) => HistoryViewModel(repository: historyRepository),
        ),
        ChangeNotifierProvider<ThresholdsViewModel>(
          create: (_) => ThresholdsViewModel(repository: deviceRepository),
        ),
      ],
      child: MaterialApp(
        title: AppStrings.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: ThemeMode.system,
        // Localización en español (materiales, diálogos y fechas).
        locale: const Locale('es', 'PE'),
        supportedLocales: const <Locale>[
          Locale('es', 'PE'),
          Locale('es'),
          Locale('en'),
        ],
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        initialRoute: AppRoutes.splash,
        routes: <String, WidgetBuilder>{
          AppRoutes.splash: (_) => const SplashScreen(),
          AppRoutes.login: (_) => const LoginScreen(),
          AppRoutes.register: (_) => const RegisterScreen(),
          AppRoutes.home: (_) => const HomeScreen(),
          AppRoutes.scheduleEdit: (_) => const ScheduleEditScreen(),
          AppRoutes.thresholds: (_) => const ThresholdsScreen(),
        },
      ),
    );
  }
}
