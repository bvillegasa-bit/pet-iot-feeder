import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/models/activity_event.dart';
import '../../data/repositories/history_repository.dart';

/// ViewModel del historial: eventos filtrados por mes (retención ≥ 1 mes).
class HistoryViewModel extends ChangeNotifier {
  HistoryViewModel({required HistoryRepository repository})
      : _repository = repository;

  final HistoryRepository _repository;

  StreamSubscription<List<ActivityEvent>>? _sub;
  String? _deviceId;

  List<ActivityEvent> _allEvents = <ActivityEvent>[];
  DateTime selectedMonth =
      DateTime(DateTime.now().year, DateTime.now().month);

  /// Filtro por categoría de evento (US-502).
  HistoryTypeFilter typeFilter = HistoryTypeFilter.all;
  bool isLoading = true;
  String? errorMessage;

  /// Todos los eventos cargados.
  List<ActivityEvent> get allEvents => _allEvents;

  /// Meses disponibles con eventos (para el selector).
  List<DateTime> get availableMonths =>
      HistoryRepository.availableMonths(_allEvents);

  /// Eventos del mes y categoría seleccionados (orden desc por timestamp).
  List<ActivityEvent> get events => HistoryRepository.filterByType(
        HistoryRepository.filterByMonth(_allEvents, selectedMonth),
        typeFilter,
      );

  /// Cantidad de eventos por día del mes seleccionado (para gráfica).
  Map<int, int> get eventsPerDay {
    final Map<int, int> byDay = <int, int>{};
    for (final ActivityEvent e in events) {
      final DateTime d = DateTime.fromMillisecondsSinceEpoch(e.timestamp);
      byDay[d.day] = (byDay[d.day] ?? 0) + 1;
    }
    return byDay;
  }

  /// Etiqueta del mes seleccionado ("octubre 2026").
  String get selectedMonthLabel =>
      HistoryRepository.monthLabel(selectedMonth);

  /// Inicia la escucha de eventos del dispositivo.
  void start(String deviceId) {
    if (_deviceId == deviceId && _sub != null) return;
    stop();
    _deviceId = deviceId;
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    _sub = _repository.watchEvents(deviceId).listen(
      (List<ActivityEvent> events) {
        _allEvents = events;
        isLoading = false;
        errorMessage = null;
        _ensureMonthHasSelection();
        notifyListeners();
      },
      onError: (Object e) {
        isLoading = false;
        errorMessage = 'No se pudo cargar el historial: $e';
        notifyListeners();
      },
    );
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
  }

  /// Cambia el mes seleccionado.
  void setMonth(DateTime month) {
    selectedMonth = DateTime(month.year, month.month);
    notifyListeners();
  }

  /// Cambia el filtro por categoría (US-502).
  void setTypeFilter(HistoryTypeFilter filter) {
    if (typeFilter == filter) return;
    typeFilter = filter;
    notifyListeners();
  }

  /// Si el mes seleccionado no tiene eventos pero otros sí, mueve la
  /// selección al mes más reciente disponible.
  void _ensureMonthHasSelection() {
    final List<DateTime> months = availableMonths;
    if (months.isEmpty) return;
    final bool hasData = HistoryRepository.filterByMonth(
      _allEvents,
      selectedMonth,
    ).isNotEmpty;
    if (!hasData && !months.contains(selectedMonth)) {
      selectedMonth = months.first;
    }
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}
