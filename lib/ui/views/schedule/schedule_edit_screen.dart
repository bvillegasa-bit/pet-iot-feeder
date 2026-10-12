import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../data/models/feeding_schedule.dart';
import '../../viewmodels/schedule_viewmodel.dart';

/// Formulario para crear/editar un horario de dispensación.
///
/// Rutas: se abre sin argumentos para crear, o con un [FeedingSchedule]
/// (o su scheduleId) para editar.
class ScheduleEditScreen extends StatefulWidget {
  const ScheduleEditScreen({super.key});

  @override
  State<ScheduleEditScreen> createState() => _ScheduleEditScreenState();
}

class _ScheduleEditScreenState extends State<ScheduleEditScreen> {
  static const Map<int, String> _dayNames = <int, String>{
    1: 'L',
    2: 'M',
    3: 'X',
    4: 'J',
    5: 'V',
    6: 'S',
    7: 'D',
  };

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _foodController = TextEditingController();
  final TextEditingController _waterController = TextEditingController();

  bool _initialized = false;
  bool _isNew = true;
  FeedingSchedule? _schedule;

  TimeOfDay _time = const TimeOfDay(hour: 7, minute: 0);
  String _target = 'both';
  List<int> _days = <int>[1, 2, 3, 4, 5, 6, 7];
  bool _enabled = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    final Object? args = ModalRoute.of(context)?.settings.arguments;
    if (args is FeedingSchedule) {
      _applySchedule(args, isNew: false);
    } else if (args is String) {
      final FeedingSchedule? found =
          context.read<ScheduleViewModel>().findById(args);
      if (found != null) {
        _applySchedule(found, isNew: false);
      } else {
        // Aún no cargado: se resuelve al llegar los datos.
        context.read<ScheduleViewModel>().addListener(_resolveById);
      }
    } else {
      _schedule = context.read<ScheduleViewModel>().newSchedule();
      _isNew = true;
    }
  }

  void _resolveById() {
    final Object? args = ModalRoute.of(context)?.settings.arguments;
    if (args is! String || _schedule != null || !mounted) return;
    final FeedingSchedule? found =
        context.read<ScheduleViewModel>().findById(args);
    if (found != null) {
      context.read<ScheduleViewModel>().removeListener(_resolveById);
      setState(() => _applySchedule(found, isNew: false));
    }
  }

  void _applySchedule(FeedingSchedule schedule, {required bool isNew}) {
    _schedule = schedule;
    _isNew = isNew;
    _target = schedule.target;
    _days = List<int>.of(schedule.days);
    _enabled = schedule.enabled;
    final List<String> parts = schedule.time.split(':');
    _time = TimeOfDay(
      hour: int.tryParse(parts.isNotEmpty ? parts[0] : '7') ?? 7,
      minute: int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0,
    );
    _foodController.text = schedule.foodAmountG.toString();
    _waterController.text = schedule.waterAmountMl.toString();
  }

  @override
  void dispose() {
    _foodController.dispose();
    _waterController.dispose();
    super.dispose();
  }

  String get _timeLabel =>
      '${_time.hour.toString().padLeft(2, '0')}:'
      '${_time.minute.toString().padLeft(2, '0')}';

  Future<void> _pickTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: _time,
      helpText: 'Hora de dispensación',
    );
    if (picked != null) setState(() => _time = picked);
  }

  bool get _includesFood => _target == 'both' || _target == 'food';
  bool get _includesWater => _target == 'both' || _target == 'water';

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_days.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecciona al menos un día.')),
      );
      return;
    }
    final FeedingSchedule? base = _schedule;
    if (base == null) return;

    final FeedingSchedule updated = base.copyWith(
      time: _timeLabel,
      target: _target,
      days: _days,
      foodAmountG: _includesFood
          ? (int.tryParse(_foodController.text) ?? base.foodAmountG)
          : 0,
      waterAmountMl: _includesWater
          ? (int.tryParse(_waterController.text) ?? base.waterAmountMl)
          : 0,
      enabled: _enabled,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );

    final bool ok =
        await context.read<ScheduleViewModel>().save(updated);
    if (!mounted) return;
    if (ok) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final FeedingSchedule? base = _schedule;
    if (base == null || _isNew) return;
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Eliminar horario'),
        content: Text(
          '¿Eliminar el horario de las $_timeLabel? El ESP32 dejará de '
          'ejecutarlo al sincronizar.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    final bool ok =
        await context.read<ScheduleViewModel>().delete(base.scheduleId);
    if (!mounted) return;
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final ScheduleViewModel vm = context.watch<ScheduleViewModel>();
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'Nuevo horario' : 'Editar horario'),
        actions: <Widget>[
          if (!_isNew)
            IconButton(
              onPressed: vm.isSaving ? null : _delete,
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Eliminar',
            ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              // Hora
              Card(
                child: ListTile(
                  leading: const Icon(Icons.access_time),
                  title: const Text('Hora de dispensación'),
                  subtitle: Text(
                    _timeLabel,
                    style: theme.textTheme.headlineSmall,
                  ),
                  trailing: const Icon(Icons.edit_calendar_outlined),
                  onTap: _pickTime,
                ),
              ),
              const SizedBox(height: 16),

              // Días
              Text('Días', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: _dayNames.entries.map((MapEntry<int, String> e) {
                  final bool selected = _days.contains(e.key);
                  return FilterChip(
                    label: Text(e.value),
                    selected: selected,
                    onSelected: (bool value) {
                      setState(() {
                        if (value) {
                          _days.add(e.key);
                          _days.sort();
                        } else {
                          _days.remove(e.key);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              // Target
              DropdownButtonFormField<String>(
                initialValue: _target,
                decoration: const InputDecoration(
                  labelText: '¿Qué dispensar?',
                  prefixIcon: Icon(Icons.restaurant_outlined),
                ),
                items: const <DropdownMenuItem<String>>[
                  DropdownMenuItem<String>(
                    value: 'both',
                    child: Text('Comida y agua'),
                  ),
                  DropdownMenuItem<String>(
                    value: 'food',
                    child: Text('Solo comida'),
                  ),
                  DropdownMenuItem<String>(
                    value: 'water',
                    child: Text('Solo agua'),
                  ),
                ],
                onChanged: (String? value) {
                  if (value != null) setState(() => _target = value);
                },
              ),
              const SizedBox(height: 16),

              // Cantidades
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextFormField(
                      controller: _foodController,
                      enabled: _includesFood,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Comida (g)',
                        prefixIcon: Icon(Icons.fastfood_outlined),
                      ),
                      validator: (String? v) {
                        if (!_includesFood) return null;
                        final int? n = int.tryParse(v ?? '');
                        if (n == null || n <= 0) {
                          return 'Ingresa gramos > 0';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _waterController,
                      enabled: _includesWater,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Agua (ml)',
                        prefixIcon: Icon(Icons.water_drop_outlined),
                      ),
                      validator: (String? v) {
                        if (!_includesWater) return null;
                        final int? n = int.tryParse(v ?? '');
                        if (n == null || n <= 0) {
                          return 'Ingresa ml > 0';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Horario activo'),
                subtitle:
                    const Text('El ESP32 lo ejecutará en los días indicados.'),
                value: _enabled,
                onChanged: (bool value) => setState(() => _enabled = value),
              ),
              const SizedBox(height: 16),

              if (vm.errorMessage != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    vm.errorMessage!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),

              FilledButton(
                onPressed: vm.isSaving ? null : _save,
                child: vm.isSaving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(_isNew ? 'Crear horario' : 'Guardar cambios'),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
