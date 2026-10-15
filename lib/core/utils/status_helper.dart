import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../constants/app_colors.dart';
import '../constants/app_config.dart';

/// Utilidades de cálculo y formato para niveles y estados del dispositivo.
class StatusHelper {
  StatusHelper._();

  /// Calcula el porcentaje de nivel (0-100) a partir de un valor crudo.
  /// [maxValue] es la capacidad total del depósito.
  static int percentage(num value, num maxValue) {
    if (maxValue <= 0) return 0;
    final double p = (value / maxValue) * 100;
    if (p.isNaN || p.isInfinite) return 0;
    return p.round().clamp(0, 100);
  }

  /// Color según el nivel: rojo < 15%, naranja < 40%, verde el resto.
  static Color levelColor(int percent) {
    if (percent < AppConfig.lowLevelThreshold) return AppColors.levelLow;
    if (percent < AppConfig.warningLevelThreshold) {
      return AppColors.levelWarning;
    }
    return AppColors.levelOk;
  }

  /// Etiqueta legible del nivel.
  static String levelLabel(int percent) {
    if (percent < AppConfig.lowLevelThreshold) return 'Nivel bajo';
    if (percent < AppConfig.warningLevelThreshold) return 'Nivel medio';
    return 'Nivel óptimo';
  }

  /// Estado del dispositivo en texto (idle|dispensing|error|low).
  static String statusLabel(String status) {
    switch (status) {
      case 'dispensing':
        return 'Dispensando';
      case 'error':
        return 'Error';
      case 'low':
        return 'Nivel bajo';
      case 'idle':
      default:
        return 'En reposo';
    }
  }

  /// Icono asociado al estado del dispositivo.
  static IconData statusIcon(String status) {
    switch (status) {
      case 'dispensing':
        return Icons.autorenew;
      case 'error':
        return Icons.error_outline;
      case 'low':
        return Icons.warning_amber_outlined;
      case 'idle':
      default:
        return Icons.check_circle_outline;
    }
  }

  /// Color asociado al estado del dispositivo (US-204).
  static Color statusColor(String status) {
    switch (status) {
      case 'dispensing':
        return AppColors.eventDispense;
      case 'error':
        return AppColors.error;
      case 'low':
        return AppColors.levelLow;
      case 'idle':
      default:
        return AppColors.levelOk;
    }
  }

  /// Descripción ampliada del estado del dispositivo (US-204).
  static String statusDescription(String status) {
    switch (status) {
      case 'dispensing':
        return 'Dispensando ahora mismo';
      case 'error':
        return 'El dispositivo reportó un error';
      case 'low':
        return 'Nivel de depósito bajo';
      case 'idle':
      default:
        return 'En reposo, listo para dispensar';
    }
  }

  /// Formatea un timestamp epoch (ms) como fecha/hora local legible.
  static String formatTimestamp(int? epochMs) {
    if (epochMs == null || epochMs <= 0) return '—';
    final DateTime d = DateTime.fromMillisecondsSinceEpoch(epochMs);
    return DateFormat('dd/MM/yyyy HH:mm').format(d);
  }

  /// "hace X min", "hace X h", "hace X d" para `lastSeen`.
  static String relativeTime(int? epochMs) {
    if (epochMs == null || epochMs <= 0) return 'desconocido';
    final DateTime d = DateTime.fromMillisecondsSinceEpoch(epochMs);
    final Duration diff = DateTime.now().difference(d);
    if (diff.inMinutes < 1) return 'hace unos segundos';
    if (diff.inMinutes < 60) return 'hace ${diff.inMinutes} min';
    if (diff.inHours < 24) return 'hace ${diff.inHours} h';
    return 'hace ${diff.inDays} d';
  }

  /// Formatea "07:00" ya almacenado o DateTime a "HH:mm".
  static String formatTime(String time) => time;
}
