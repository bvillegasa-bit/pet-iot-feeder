/// Rutas nombradas de la app (MaterialApp.onGenerateRoute / routes).
class AppRoutes {
  AppRoutes._();

  static const String splash = '/';
  static const String login = '/login';
  static const String register = '/register';
  static const String home = '/home';
  static const String dashboard = '/home/dashboard';
  static const String schedule = '/home/schedule';
  static const String scheduleEdit = '/home/schedule/edit';
  static const String history = '/home/history';
  static const String settings = '/home/settings';
  static const String thresholds = '/home/settings/thresholds';

  /// Argumento opcional para editar un horario existente (scheduleId).
  static const String scheduleEditArg = 'scheduleId';
}
