import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../dashboard/dashboard_screen.dart';
import '../history/history_screen.dart';
import '../schedule/schedule_screen.dart';
import '../settings/settings_screen.dart';

/// Contenedor principal con BottomNavigationBar:
/// Dashboard | Horarios | Historial | Ajustes.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;

  static const List<String> _titles = <String>[
    'Dashboard',
    'Horarios',
    'Historial',
    'Ajustes',
  ];

  @override
  Widget build(BuildContext context) {
    final AuthViewModel auth = context.watch<AuthViewModel>();

    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_index]),
        actions: <Widget>[
          if (auth.isDemo)
            const Padding(
              padding: EdgeInsets.only(right: 12),
              child: Icon(Icons.science_outlined),
            ),
        ],
      ),
      body: Column(
        children: <Widget>[
          if (auth.isDemo) const _DemoBanner(),
          Expanded(
            child: IndexedStack(
              index: _index,
              children: const <Widget>[
                DashboardScreen(),
                ScheduleScreen(),
                HistoryScreen(),
                SettingsScreen(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (int value) =>
            setState(() => _index = value),
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.schedule_outlined),
            selectedIcon: Icon(Icons.schedule),
            label: 'Horarios',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'Historial',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Ajustes',
          ),
        ],
      ),
    );
  }
}

/// Banner "Modo demo" visible cuando Firebase no está configurado.
class DemoBanner extends StatelessWidget {
  const DemoBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return const _DemoBanner();
  }
}

class _DemoBanner extends StatelessWidget {
  const _DemoBanner();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.demoBanner,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(
          children: <Widget>[
            const Icon(Icons.info_outline,
                size: 16, color: AppColors.onDemoBanner),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                AppStrings.demoBanner,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.onDemoBanner,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
