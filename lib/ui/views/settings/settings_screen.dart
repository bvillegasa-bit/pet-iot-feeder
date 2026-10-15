import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/utils/status_helper.dart';
import '../../../data/models/device.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/dashboard_viewmodel.dart';

/// Ajustes: perfil de usuario, información del dispositivo y cerrar sesión.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text(AppStrings.logoutConfirmTitle),
        content: const Text(AppStrings.logoutConfirmBody),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
    if (confirm != true || !context.mounted) return;

    await context.read<AuthViewModel>().logout();
    if (!context.mounted) return;
    Navigator.pushNamedAndRemoveUntil(
      context,
      AppRoutes.splash,
      (Route<dynamic> route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final AuthViewModel auth = context.watch<AuthViewModel>();
    final DashboardViewModel dashboard =
        context.watch<DashboardViewModel>();
    final ThemeData theme = Theme.of(context);
    final Device? device = dashboard.device;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        // --- Perfil --------------------------------------------------------
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: <Widget>[
                CircleAvatar(
                  radius: 28,
                  child: Text(
                    (auth.user?.displayName.isNotEmpty ?? false)
                        ? auth.user!.displayName[0].toUpperCase()
                        : '?',
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        auth.user?.displayName ?? 'Sin nombre',
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        auth.user?.email ?? '',
                        style: theme.textTheme.bodySmall,
                      ),
                      if (auth.isDemo)
                        Text(
                          'Cuenta demo',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // --- Dispositivo ---------------------------------------------------
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Dispositivo', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                _InfoRow(
                  label: 'Nombre',
                  value: device?.name ?? '—',
                ),
                _InfoRow(
                  label: 'Device ID',
                  value: device?.deviceId ??
                      auth.primaryDeviceId ??
                      'sin vincular',
                ),
                _InfoRow(label: 'Modelo', value: device?.model ?? '—'),
                _InfoRow(label: 'Firmware', value: device?.fw ?? '—'),
                _InfoRow(
                  label: 'Estado',
                  value: device == null
                      ? '—'
                      : '${StatusHelper.statusLabel(device.status)} · '
                          '${device.online ? 'en línea' : 'desconectado'}',
                ),
                _InfoRow(
                  label: 'Última actividad',
                  value: device == null
                      ? '—'
                      : StatusHelper.formatTimestamp(device.lastSeen),
                ),
                const Divider(height: 20),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.notifications_active_outlined),
                  title: const Text('Umbrales de alerta'),
                  subtitle: const Text(
                      'Nivel de comida/agua y cooldown de notificaciones'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: auth.primaryDeviceId == null
                      ? null
                      : () => Navigator.pushNamed(
                            context,
                            AppRoutes.thresholds,
                          ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // --- Información app -----------------------------------------------
        Card(
          child: Column(
            children: <Widget>[
              ListTile(
                leading: const Icon(Icons.folder_outlined),
                title: const Text('Documentación'),
                subtitle: const Text('docs/arquitectura.md · docs/backlog.md'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showAboutDialog(
                  context: context,
                  applicationName: AppStrings.appName,
                  applicationVersion: '1.0.0+1',
                  applicationLegalese:
                      'Proyecto académico UCV — Gestión de IoT (2026).',
                ),
              ),
              if (auth.isDemo)
                ListTile(
                  leading: const Icon(Icons.science_outlined),
                  title: const Text('Modo demo activo'),
                  subtitle:
                      const Text('Configura Firebase con flutterfire configure '
                          'para usar datos reales.'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: theme.colorScheme.error,
            minimumSize: const Size.fromHeight(48),
            side: BorderSide(color: theme.colorScheme.error),
          ),
          onPressed: auth.isBusy ? null : () => _logout(context),
          icon: const Icon(Icons.logout),
          label: const Text('Cerrar sesión'),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 130,
            child: Text(label,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.outline)),
          ),
          Expanded(child: Text(value, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
