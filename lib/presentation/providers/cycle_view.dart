import '../../core/date_utils.dart';
import '../../domain/entities/cycle_intelligence.dart';
import '../../domain/services/cycle_intelligence_engine.dart';
import '../../domain/services/cycle_prediction_engine.dart';
import 'cycle_providers.dart';

enum CyclePhase {
  unknown,
  period,
  predictedPeriod,
  follicular,
  fertile,
  ovulation,
  thermal,
  luteal,
}

extension CyclePhaseLabel on CyclePhase {
  String get label => switch (this) {
    CyclePhase.unknown => 'Sem histórico',
    CyclePhase.period => 'Menstruação registrada',
    CyclePhase.predictedPeriod => 'Menstruação prevista',
    CyclePhase.follicular => 'Fase folicular',
    CyclePhase.fertile => 'Janela fértil estimada',
    CyclePhase.ovulation => 'Ovulação estimada',
    CyclePhase.thermal => 'Ovulação sugerida pela BBT',
    CyclePhase.luteal => 'Fase lútea estimada',
  };
}

class CycleView {
  CycleView(this.data)
    : _logs = {for (final log in data.logs) civilDate(log.date): log},
      _completedCycles = data.cycles
          .where((cycle) => cycle.endDate != null)
          .toList();

  final LocalCycleData data;
  final Map<DateTime, DailyLogEntity> _logs;
  final List<CycleEntity> _completedCycles;
  final _cyclesByDay = <DateTime, CycleEntity?>{};
  final _intelligenceByCycle = <DateTime, List<CycleDayInsight>>{};
  static const _engine = CyclePredictionEngine();
  static const _intelligence = CycleIntelligenceEngine();

  DailyLogEntity? logOn(DateTime day) => _logs[civilDate(day)];

  CycleEntity? cycleOn(DateTime date) {
    final day = civilDate(date);
    return _cyclesByDay.putIfAbsent(day, () => _findCycle(day));
  }

  CycleEntity? _findCycle(DateTime day) {
    for (final cycle in data.cycles.reversed) {
      if (day.isBefore(civilDate(cycle.startDate))) continue;
      final end = cycle.endDate;
      if (end != null) {
        return day.isBefore(civilDate(end)) ? cycle : null;
      }

      // Predictions begin where the observed cycle's modeled window ends.
      final next = nextPeriod(cycle);
      if (day.isBefore(next)) return cycle;
      final length = cycle.cycleLength;
      final elapsed = civilDaysBetween(next, day);
      final start = addCivilDays(next, elapsed ~/ length * length);
      return _engine.predictCycle(
        startDate: start,
        history: _completedCycles,
        logs: const [],
        fallbackCycleLength: data.profile?.averageCycleLength ?? 28,
      );
    }
    return null;
  }

  bool isMenstrual(DateTime date) => switch (logOn(date)?.flowIntensity) {
    FlowIntensity.light || FlowIntensity.medium || FlowIntensity.heavy => true,
    _ => false,
  };

  bool isProjected(CycleEntity cycle) =>
      !data.cycles.any((item) => sameCivilDay(item.startDate, cycle.startDate));

  bool windowClosed(DateTime date, CycleEntity cycle) {
    if (cycle.confirmedOvulationDate == null) return false;
    return _engine.isFertileWindowClosed(
      data.logs,
      cycleStart: cycle.startDate,
      cycleEnd: cycle.endDate,
      at: date,
    );
  }

  CyclePhase phaseOn(DateTime date, [CycleEntity? resolved]) {
    if (isMenstrual(date)) return CyclePhase.period;
    final cycle = resolved ?? cycleOn(date);
    if (cycle == null) return CyclePhase.unknown;
    final projected = isProjected(cycle);
    final dayNumber = civilDaysBetween(cycle.startDate, date) + 1;
    if (projected && dayNumber <= (data.profile?.averageBleedingLength ?? 5)) {
      return CyclePhase.predictedPeriod;
    }

    final ovulation = moment(cycle);
    if (sameCivilDay(date, ovulation)) {
      return cycle.confirmedOvulationDate == null
          ? CyclePhase.ovulation
          : CyclePhase.thermal;
    }
    final dayStart = civilDate(date);
    final dayEnd = addCivilDays(dayStart, 1);
    if (!windowClosed(dayStart, cycle) &&
        dayEnd.isAfter(ovulation.subtract(const Duration(hours: 120))) &&
        !dayStart.isAfter(ovulation.add(const Duration(hours: 24)))) {
      return CyclePhase.fertile;
    }
    return dayStart.isBefore(civilDate(ovulation))
        ? CyclePhase.follicular
        : CyclePhase.luteal;
  }

  static DateTime nextPeriod(CycleEntity cycle) {
    final nominal = addCivilDays(civilDate(cycle.startDate), cycle.cycleLength);
    final followingOvulation = addCivilDays(
      civilDate(moment(cycle)),
      cycle.lutealPhaseLength + 1,
    );
    return cycle.endDate ??
        (followingOvulation.isAfter(nominal) ? followingOvulation : nominal);
  }

  static DateTime moment(CycleEntity cycle) =>
      cycle.confirmedOvulationDate ?? cycle.predictedOvulationDate;

  CycleDayInsight? intelligenceOn(DateTime date, [CycleEntity? resolved]) {
    final cycle = resolved ?? cycleOn(date);
    if (cycle == null) return null;
    final index = civilDaysBetween(cycle.startDate, date);
    final curve = intelligenceCurve(cycle);
    return index >= 0 && index < curve.length ? curve[index] : null;
  }

  List<CycleDayInsight> intelligenceCurve(CycleEntity cycle) =>
      _intelligenceByCycle.putIfAbsent(
        civilDate(cycle.startDate),
        () => _intelligence.hormoneCurve(
          cycle: _planningCycle(cycle),
          history: _completedCycles,
          logs: data.logs,
        ),
      );

  bool suggestsSlowingDown(DateTime date, [CycleEntity? resolved]) {
    final cycle = resolved ?? cycleOn(date);
    if (cycle == null) return false;
    final days = civilDaysBetween(date, nextPeriod(cycle));
    if (days < 1 || days > 4) return false;
    return intelligenceOn(date, cycle)?.energy.suggestSlowingDown ?? false;
  }

  bool hasHigherEnergyPattern(DateTime date, [CycleEntity? resolved]) =>
      intelligenceOn(date, resolved)?.energy.hasRecurringHigherEnergy ?? false;

  CycleEntity _planningCycle(CycleEntity cycle) {
    final length = civilDaysBetween(cycle.startDate, nextPeriod(cycle));
    if (cycle.endDate != null || length == cycle.cycleLength) return cycle;
    return CycleEntity(
      id: cycle.id,
      startDate: cycle.startDate,
      predictedOvulationDate: cycle.predictedOvulationDate,
      confirmedOvulationDate: cycle.confirmedOvulationDate,
      cycleLength: length,
      lutealPhaseLength: cycle.lutealPhaseLength,
      lhBasedOvulation: cycle.lhBasedOvulation,
    );
  }

  EducationalFertilityIndex fertilityAt(DateTime date, CycleEntity cycle) =>
      _intelligence.calculateHourlyFertilityIndex(date, moment(cycle));

  List<EducationalFertilityIndex> fertilityHours(
    DateTime day,
    CycleEntity cycle,
  ) => [
    for (var hour = 0; hour < 24; hour++)
      if (DateTime(day.year, day.month, day.day, hour).hour == hour)
        fertilityAt(DateTime(day.year, day.month, day.day, hour), cycle),
  ];

  HourlyFertilityPoint point(DateTime date, CycleEntity cycle) =>
      _engine.calculateHourlyProbability(date, moment(cycle));

  List<HourlyFertilityPoint> hours(DateTime day, CycleEntity cycle) => [
    for (var hour = 0; hour < 24; hour++)
      if (DateTime(day.year, day.month, day.day, hour).hour == hour)
        point(DateTime(day.year, day.month, day.day, hour), cycle),
  ];
}
