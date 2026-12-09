import '../../core/date_utils.dart';
import '../entities/cycle_entity.dart';
import '../entities/cycle_intelligence.dart';
import '../entities/daily_log_entity.dart';
import 'cycle_prediction_engine.dart';

/// Deterministic educational models. Phase does not predict cognitive ability.
class CycleIntelligenceEngine {
  const CycleIntelligenceEngine({
    this.predictionEngine = const CyclePredictionEngine(),
  });
  final CyclePredictionEngine predictionEngine;

  CycleEntity predictCycle({
    required DateTime startDate,
    required List<CycleEntity> history,
    required List<DailyLogEntity> logs,
    int fallbackCycleLength = 28,
    DateTime? endDate,
  }) => predictionEngine.predictCycle(
    startDate: startDate,
    history: history,
    logs: logs,
    fallbackCycleLength: fallbackCycleLength,
    endDate: endDate,
  );

  /// Educational reference weights from the requested curve, scaled by 100/33.
  /// Base anchors (never individual percentages): <−120h: 1.5; −120..−72h:
  /// 4→15; −72..−24h: 20→30; −24..0h: 30→33; 0..24h: 15→2;
  /// >24h: 1. Discontinuities preserve the stated reference bands.
  EducationalFertilityIndex calculateHourlyFertilityIndex(
    DateTime targetHour,
    DateTime ovulationMoment,
  ) {
    final t =
        targetHour.difference(ovulationMoment).inMicroseconds /
        Duration.microsecondsPerHour;
    double weight;
    if (t < -120) {
      weight = 1.5;
    } else if (t < -72) {
      weight = _curve(t, const [
        [-120, 4],
        [-72, 15],
      ]);
    } else if (t < -24) {
      weight = _curve(t, const [
        [-72, 20],
        [-24, 30],
      ]);
    } else if (t <= 0) {
      weight = _curve(t, const [
        [-24, 30],
        [0, 33],
      ]);
    } else if (t <= 24) {
      weight = _curve(t, const [
        [0, 15],
        [24, 2],
      ]);
    } else {
      weight = 1;
    }
    return EducationalFertilityIndex(
      dateTime: targetHour,
      value: (weight / 33 * 100).clamp(0.0, 100.0).toDouble(),
      hoursFromOvulation: t,
      windowStart: ovulationMoment.subtract(const Duration(hours: 120)),
      windowEnd: ovulationMoment.add(const Duration(hours: 24)),
    );
  }

  CycleDayInsight insightForDate({
    required DateTime targetDate,
    required CycleEntity cycle,
    List<CycleEntity> history = const [],
    List<DailyLogEntity> logs = const [],
  }) {
    return _dayInsight(
      targetDate: targetDate,
      cycle: cycle,
      menstrualDays: _menstrualDays(cycle, history, logs),
      energyHistory: _summarizeEnergy(cycle, history, logs),
    );
  }

  CycleDayInsight _dayInsight({
    required DateTime targetDate,
    required CycleEntity cycle,
    required int menstrualDays,
    required _EnergyHistory energyHistory,
  }) {
    final length = _length(cycle);
    final day = civilDaysBetween(cycle.startDate, targetDate);
    if (length <= 0 || day < 0 || day >= length) {
      throw ArgumentError('A data deve pertencer ao ciclo informado.');
    }
    final ovulation =
        cycle.confirmedOvulationDate ?? cycle.predictedOvulationDate;
    final cycleEnd =
        cycle.endDate ?? addCivilDays(civilDate(cycle.startDate), length);
    final sinceOvulation = targetDate.difference(ovulation);
    final fromOvulation =
        sinceOvulation.inMicroseconds / Duration.microsecondsPerDay;
    final lutealDuration = cycleEnd.difference(ovulation).inMicroseconds;
    final lutealTime = fromOvulation > 0 && lutealDuration > 0
        ? sinceOvulation.inMicroseconds / lutealDuration * 14
        : fromOvulation;
    final phase = day < menstrualDays
        ? IntelligenceCyclePhase.menstrual
        : fromOvulation >= -1.5 && fromOvulation <= 1
        ? IntelligenceCyclePhase.ovulatory
        : fromOvulation < 0
        ? IntelligenceCyclePhase.follicular
        : IntelligenceCyclePhase.luteal;
    return CycleDayInsight(
      date: targetDate,
      cycleDay: day + 1,
      phase: phase,
      hormones: _hormones(fromOvulation, lutealTime),
      energy: _energy(targetDate, cycle, energyHistory),
      optionalSuggestion: switch (phase) {
        IntelligenceCyclePhase.menstrual =>
          'Se fizer sentido para você, reserve pausas e autocuidado; '
              'ajuste as tarefas à disposição de hoje.',
        IntelligenceCyclePhase.follicular =>
          'Se desejar e estiver com disposição, experimente aprender ou '
              'iniciar algo. A fase não determina foco ou capacidade.',
        IntelligenceCyclePhase.ovulatory =>
          'Encontros ou apresentações são opções conforme sua preferência '
              'e disposição; não há garantia de maior desempenho nesta fase.',
        IntelligenceCyclePhase.luteal =>
          'Se ajudar, organize pendências e distribua pausas conforme '
              'seus registros e como você se sente.',
      },
    );
  }

  List<CycleDayInsight> hormoneCurve({
    required CycleEntity cycle,
    List<CycleEntity> history = const [],
    List<DailyLogEntity> logs = const [],
  }) {
    final menstrualDays = _menstrualDays(cycle, history, logs);
    final energyHistory = _summarizeEnergy(cycle, history, logs);
    return List.unmodifiable([
      for (var i = 0; i < _length(cycle); i++)
        _dayInsight(
          targetDate: DateTime(
            cycle.startDate.year,
            cycle.startDate.month,
            cycle.startDate.day + i,
            12,
          ),
          cycle: cycle,
          menstrualDays: menstrualDays,
          energyHistory: energyHistory,
        ),
    ]);
  }

  int _length(CycleEntity cycle) => cycle.endDate == null
      ? cycle.cycleLength
      : civilDaysBetween(cycle.startDate, cycle.endDate!);

  int _menstrualDays(
    CycleEntity cycle,
    List<CycleEntity> history,
    List<DailyLogEntity> logs,
  ) {
    int? observed(CycleEntity c) {
      final length = _length(c);
      final offsets = logs
          .where(
            (l) =>
                l.flowIntensity != FlowIntensity.none &&
                l.flowIntensity != FlowIntensity.spotting,
          )
          .map((l) => civilDaysBetween(c.startDate, l.date))
          .where((d) => d >= 0 && d < 10 && d < length)
          .toList();
      return offsets.isEmpty
          ? null
          : offsets.reduce((a, b) => a > b ? a : b) + 1;
    }

    final current = observed(cycle);
    if (current != null) return current;
    final values = history
        .where((c) => c.endDate != null && !c.endDate!.isAfter(cycle.startDate))
        .map(observed)
        .whereType<int>()
        .toList();
    return values.isEmpty
        ? 5
        : (values.reduce((a, b) => a + b) / values.length).round();
  }

  HormoneEstimate _hormones(double t, double lutealTime) {
    // E2 and LH peak 30 hours before ovulation. The post-ovulation E2 and
    // progesterone profiles reach their second and main peaks at mid-luteal.
    return HormoneEstimate(
      estrogen: _curve(lutealTime, const [
        [-20, 8],
        [-10, 15],
        [-5, 45],
        [-1.25, 100],
        [1, 25],
        [7, 55],
        [11, 25],
        [14, 8],
      ]),
      progesterone: _curve(lutealTime, const [
        [-20, 5],
        [0, 5],
        [3, 50],
        [7, 100],
        [11, 50],
        [14, 5],
      ]),
      lh: _curve(t, const [
        [-20, 5],
        [-3, 5],
        [-1.25, 100],
        [0, 12],
        [1, 5],
        [17, 5],
      ]),
    );
  }

  double _curve(double t, List<List<double>> anchors) {
    if (t <= anchors.first[0]) return anchors.first[1];
    for (var i = 1; i < anchors.length; i++) {
      if (t <= anchors[i][0]) {
        final a = anchors[i - 1];
        final b = anchors[i];
        final x = (t - a[0]) / (b[0] - a[0]);
        return a[1] + (b[1] - a[1]) * x * x * (3 - 2 * x);
      }
    }
    return anchors.last[1];
  }

  _EnergyHistory _summarizeEnergy(
    CycleEntity cycle,
    List<CycleEntity> history,
    List<DailyLogEntity> logs,
  ) {
    final completed = <DateTime, CycleEntity>{
      for (final item in history)
        if (item.endDate != null &&
            civilDaysBetween(item.endDate!, cycle.startDate) >= 0 &&
            _length(item) > 0)
          civilDate(item.startDate): item,
    };
    if (completed.length < 3) return const _EnergyHistory();

    DateTime? first;
    DateTime? last;
    var observedCycles = 0;
    var slowdownCycles = 0;
    final higherCyclesByOffset = <int, int>{};

    for (final item in completed.values) {
      final observed = logs.where((log) => _contains(item, log.date));
      if (observed.isEmpty) continue;
      observedCycles++;
      final higherOffsets = <int>{};
      final lowerOffsets = <int>{};
      var nearingPeriodDiscomfort = false;
      final ovulation =
          item.confirmedOvulationDate ?? item.predictedOvulationDate;
      for (final log in observed) {
        if (first == null || log.date.isBefore(first)) first = log.date;
        if (last == null || log.date.isAfter(last)) last = log.date;
        final signals = _signals(log).map(_normalizeSignal).toSet();
        final offset = civilDaysBetween(ovulation, log.date);
        if (signals.any(_lowSignals.contains)) {
          lowerOffsets.add(offset);
          final daysLeft = civilDaysBetween(log.date, item.endDate!);
          if (daysLeft >= 1 && daysLeft <= 4) nearingPeriodDiscomfort = true;
        }
        if (signals.any(_higherSignals.contains)) {
          higherOffsets.addAll([offset - 1, offset, offset + 1]);
        }
      }
      if (nearingPeriodDiscomfort) slowdownCycles++;
      // A cycle casts at most one vote per matching day. An explicit lower
      // energy report in the same window rules out a higher-energy inference.
      for (final offset in higherOffsets) {
        if (lowerOffsets.any((other) => (offset - other).abs() <= 1)) continue;
        higherCyclesByOffset.update(offset, (n) => n + 1, ifAbsent: () => 1);
      }
    }

    final earliest = first;
    final newest = last;
    final sufficient =
        observedCycles >= 3 &&
        earliest != null &&
        newest != null &&
        !civilDate(
          newest,
        ).isBefore(DateTime(earliest.year, earliest.month + 3, earliest.day));
    return _EnergyHistory(
      sufficient: sufficient,
      slowdownCycles: slowdownCycles,
      higherCyclesByOffset: higherCyclesByOffset,
    );
  }

  EnergyInsight _energy(
    DateTime target,
    CycleEntity cycle,
    _EnergyHistory history,
  ) {
    if (!history.sufficient) {
      return const EnergyInsight(
        hasSufficientObservations: false,
        supportingCycles: 0,
        message:
            'Observações insuficientes: registre como se sente por pelo '
            'menos 3 ciclos completos e 3 meses. Dias sem registro são desconhecidos.',
      );
    }
    final remaining =
        _length(cycle) - civilDaysBetween(cycle.startDate, target);
    final slowdown =
        remaining >= 1 && remaining <= 4 && history.slowdownCycles >= 3;
    final ovulation =
        cycle.confirmedOvulationDate ?? cycle.predictedOvulationDate;
    final offset = civilDaysBetween(ovulation, target);
    final higherCycles = history.higherCyclesByOffset[offset] ?? 0;
    final higher = !slowdown && higherCycles >= 3;
    return EnergyInsight(
      hasSufficientObservations: true,
      supportingCycles: higher ? higherCycles : history.slowdownCycles,
      relativeIndex: slowdown
          ? 35
          : higher
          ? 65
          : null,
      suggestSlowingDown: slowdown,
      hasRecurringHigherEnergy: higher,
      message: slowdown
          ? 'Você registrou desconforto ou pouca energia no final de ${history.slowdownCycles} '
                'ciclos. Se desejar, reserve pausas; isso não prevê sua capacidade.'
          : higher
          ? 'Você relatou mais disposição em dias parecidos de $higherCycles '
                'ciclos. Ajuste seus planos ao que estiver sentindo hoje.'
          : 'Ainda não há padrão recorrente suficiente para este dia. '
                'Dias sem registro não indicam ausência de sintomas.',
    );
  }

  bool _contains(CycleEntity cycle, DateTime date) =>
      civilDaysBetween(cycle.startDate, date) >= 0 &&
      civilDaysBetween(date, cycle.endDate!) > 0;

  /// Group-scoped selections avoid interpreting unrelated catalog IDs as moods.
  Set<String> _signals(DailyLogEntity log) {
    final values = <String>{...log.symptoms, ...log.moods};
    for (final group in const ['moods', 'symptoms']) {
      final selected = log.details?.selections[group] ?? const <String>[];
      values.addAll(selected);
      for (final category in dailyLogCatalog.where((c) => c.id == group)) {
        values.addAll(
          category.options
              .where((option) => selected.contains(option.id))
              .map((option) => option.label),
        );
      }
    }
    return values;
  }

  String _normalizeSignal(String value) {
    var normalized = value.toLowerCase().trim();
    const accents = {
      'á': 'a',
      'à': 'a',
      'â': 'a',
      'ã': 'a',
      'é': 'e',
      'ê': 'e',
      'í': 'i',
      'ó': 'o',
      'ô': 'o',
      'õ': 'o',
      'ú': 'u',
      'ç': 'c',
    };
    accents.forEach((a, b) => normalized = normalized.replaceAll(a, b));
    return normalized.replaceAll(RegExp(r'\s+'), ' ');
  }

  static const _lowSignals = {
    'fadiga',
    'fadigas',
    'colica',
    'colicas',
    'pouca energia',
    'baixa energia',
    'low_energy',
    'cramps',
    'fatigue',
    'cansaco',
    'cansada',
    'cansado',
  };

  static const _higherSignals = {
    'energetic',
    'energetica',
    'disposta',
    'muita energia',
  };
}

class _EnergyHistory {
  const _EnergyHistory({
    this.sufficient = false,
    this.slowdownCycles = 0,
    this.higherCyclesByOffset = const {},
  });

  final bool sufficient;
  final int slowdownCycles;
  final Map<int, int> higherCyclesByOffset;
}
