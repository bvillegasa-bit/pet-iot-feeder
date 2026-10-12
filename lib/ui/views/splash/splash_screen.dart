import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_strings.dart';
import '../../viewmodels/auth_viewmodel.dart';

/// Pantalla de inicio: muestra el logo y redirige según el estado de sesión
/// (autenticado → home, sin sesión → login). También anuncia el modo demo.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _navigated = false;

  @override
  Widget build(BuildContext context) {
    final AuthViewModel viewModel = context.watch<AuthViewModel>();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_navigated || !mounted) return;
      if (viewModel.isAuthenticated) {
        _navigated = true;
        Navigator.pushReplacementNamed(context, AppRoutes.home);
      } else if (viewModel.status == AuthStatus.unauthenticated) {
        _navigated = true;
        Navigator.pushReplacementNamed(context, AppRoutes.login);
      }
    });

    final ThemeData theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(Icons.pets, size: 88, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text(AppStrings.appName, style: theme.textTheme.headlineMedium),
            Text(
              AppStrings.appTagline,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.outline),
            ),
            const SizedBox(height: 32),
            const CircularProgressIndicator(),
            if (viewModel.isDemo) ...<Widget>[
              const SizedBox(height: 24),
              Text(
                AppStrings.demoBanner,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
