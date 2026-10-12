import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/constants/app_colors.dart';
import '../../data/models/activity_event.dart';

/// Fila de evento del historial (tipo, fecha, origen, cantidad, éxito).
class EventListTile extends StatelessWidget {
  const EventListTile({super.key, required this.event});

  final ActivityEvent event;

  Color get _color {
    if (event.isAlert) return AppColors.eventAlert;
    if (event.isManual) return AppColors.eventManual;
    if (event.type.startsWith('dispense')) return AppColors.eventDispense;
    return AppColors.eventSystem;
  }

  IconData get _icon {
    if (event.type == 'error') return Icons.error_outline;
    if (event.type == 'low_food' || event.type == 'low_water') {
      return Icons.warning_amber_outlined;
    }
    if (event.isManual) return Icons.touch_app;
    if (event.type.startsWith('dispense')) return Icons.fastfood;
    return Icons.swap_horiz;
  }

  @override
  Widget build(BuildContext context) {
    final DateTime date =
        DateTime.fromMillisecondsSinceEpoch(event.timestamp);
    final String fecha = DateFormat('dd/MM/yyyy HH:mm').format(date);

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: _color.withValues(alpha: 0.15),
        child: Icon(_icon, color: _color),
      ),
      title: Text(event.typeLabel),
      subtitle: Text('$fecha · ${event.originLabel}'),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Text(
            event.amountLabel,
            style: Theme.of(context).textTheme.labelLarge,
          ),
          Icon(
            event.success ? Icons.check_circle : Icons.cancel,
            size: 18,
            color: event.success ? AppColors.levelOk : AppColors.error,
          ),
        ],
      ),
    );
  }
}
