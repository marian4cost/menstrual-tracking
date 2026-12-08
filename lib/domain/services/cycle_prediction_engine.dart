import '../../core/date_utils.dart';
import '../entities/cycle_entity.dart';
import '../entities/daily_log_entity.dart';
import '../entities/hourly_fertility_point.dart';

class ThermalShiftResult {
  const ThermalShiftResult({
    required this.estimatedOvulationDate,
    required this.confirmationDate,
  });
  final DateTime estimatedOvulationDate;
  final DateTime confirmationDate;
}

/// Local, deterministic estimates. These values are not contraceptive advice.
class CyclePredictionEngine {
  const CyclePredictionEngine();

  HourlyFertilityPoint calculateHourlyProbability(
    DateTime targetHour,
    DateTime ovulationMoment,
  ) {
    final t = targetHour.difference(ovulationMoment).inMinutes / 60;
    double value;
    FertilityLevel level;
    if (t < -120) {
      value = 1.5;
      level = FertilityLevel.low;
    } else if (t < -96) {
      value = _interpolate(t, -120, -96, 4, 10);
      level = FertilityLevel.medium;
    } else if (t < -72) {
      value = _interpolate(t, -96, -72, 10, 16);
      level = FertilityLevel.medium;
    } else if (t < -48) {
      value = _interpolate(t, -72, -48, 16, 22);
      level = FertilityLevel.high;
    } else if (t < -24) {
      value = _interpolate(t, -48, -24, 22, 30);
      level = FertilityLevel.high;
    } else if (t <= 0) {
      value = _interpolate(t, -24, 0, 30, 33);
      level = FertilityLevel.peak;
    } else if (t <= 12) {
      value = _interpolate(t, 0, 12, 15, 8);
      level = FertilityLevel.medium;
    } else if (t <= 24) {
      value = _interpolate(t, 12, 24, 8, 2);
      level = FertilityLevel.low;
    } else {
      value = 1;
      level = FertilityLevel.low;
    }
    return HourlyFertilityPoint(
      dateTime: targetHour,
      hoursFromOvulation: t,
      probabilityPercentage: value,
      fertilityLevel: level,
    );
  }

  double _interpolate(double t, double a, double b, double from, double to) {
    final x = ((t - a) / (b - a)).clamp(0.0, 1.0);
    return from + (to - from) * x * x * (3 - 2 * x);
  }

  CycleEntity predictCycle({
    required DateTime startDate,
    required List<CycleEntity> history,
    required List<DailyLogEntity> logs,
    int fallbackCycleLength = 28,
    DateTime? endDate,
  }) {
    final start = civilDate(startDate);
    final previous =
        history.where((c) => civilDaysBetween(c.startDate, start) > 0).toList()
          ..sort((a, b) => b.startDate.compareTo(a.startDate));
    final valid = previous
        .where((c) => _length(c) >= 21 && _length(c) <= 40)
        .take(6)
        .toList();
    final fallback = fallbackCycleLength.clamp(21, 40);
    var length = fallback;
    if (valid.length >= 3) {
      var total = 0;
      var weights = 0;
      for (var i = 0; i < valid.length; i++) {
        final weight = valid.length - i;
        total += _length(valid[i]) * weight;
        weights += weight;
      }
      length = (total / weights).round();
    }
    final calibrated = valid
        .where(
          (c) =>
              c.endDate != null &&
              (c.confirmedOvulationDate != null || c.lhBasedOvulation),
        )
        .map(
          (c) =>
              civilDaysBetween(
                c.confirmedOvulationDate ?? c.predictedOvulationDate,
                c.endDate!,
              ) -
              1,
        )
        .where((n) => n >= 10 && n <= 17)
        .toList();
    final luteal = calibrated.isEmpty
        ? 14
        : (calibrated.reduce((a, b) => a + b) / calibrated.length).round();
    final end = endDate == null ? null : civilDate(endDate);
    final observedLength = end == null ? length : civilDaysBetween(start, end);
    // Cycle days are numbered from one. Calendar-only times use local noon.
    final estimatedDay = (observedLength - luteal).clamp(1, observedLength);
    var ovulation = DateTime(
      start.year,
      start.month,
      start.day + estimatedDay - 1,
      12,
    );
    final scoped = _scope(logs, start, end);
    final biomarkers = scoped.where((l) => _priority(l) > 0).toList()
      ..sort((a, b) {
        final priority = _priority(b).compareTo(_priority(a));
        return priority != 0 ? priority : b.date.compareTo(a.date);
      });
    var lhBased = false;
    for (final log in biomarkers) {
      final recorded = log.biomarkerRecordedAt;
      final moment = recorded != null && sameCivilDay(recorded, log.date)
          ? recorded
          : DateTime(log.date.year, log.date.month, log.date.day, 12);
      final candidate = moment.add(const Duration(hours: 30));
      if (end != null && !candidate.isBefore(end)) continue;
      ovulation = candidate;
      lhBased = _priority(log) >= 2;
      break;
    }
    final thermal = detectThermalShift(
      scoped,
      cycleStart: start,
      cycleEnd: end,
    );
    return CycleEntity(
      id: '${start.year}-${start.month.toString().padLeft(2, '0')}-${start.day.toString().padLeft(2, '0')}',
      startDate: start,
      endDate: end,
      predictedOvulationDate: thermal?.estimatedOvulationDate ?? ovulation,
      confirmedOvulationDate: thermal?.estimatedOvulationDate,
      cycleLength: observedLength,
      lutealPhaseLength: luteal,
      lhBasedOvulation: thermal == null && lhBased,
    );
  }

  int _length(CycleEntity cycle) => cycle.endDate == null
      ? cycle.cycleLength
      : civilDaysBetween(cycle.startDate, cycle.endDate!);
  int _priority(DailyLogEntity log) => log.lhTestResult == LhTestResult.peak
      ? 3
      : log.lhTestResult == LhTestResult.positive
      ? 2
      : log.cervicalMucus == CervicalMucus.eggWhite
      ? 1
      : 0;

  List<DailyLogEntity> _scope(
    List<DailyLogEntity> logs,
    DateTime start,
    DateTime? end,
  ) => logs
      .where(
        (l) =>
            civilDaysBetween(start, l.date) >= 0 &&
            (end == null || civilDaysBetween(l.date, end) > 0),
      )
      .toList();

  ThermalShiftResult? detectThermalShift(
    List<DailyLogEntity> logs, {
    required DateTime cycleStart,
    DateTime? cycleEnd,
  }) {
    final byDay = <String, DailyLogEntity>{};
    for (final log in _scope(logs, cycleStart, cycleEnd)) {
      if (log.basalBodyTemp?.isFinite != true) continue;
      final day = civilDate(log.date).toIso8601String();
      byDay[day] = log;
    }
    final readings = byDay.values.toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    for (var i = 6; i + 2 < readings.length; i++) {
      final window = readings.sublist(i - 6, i + 3);
      if (List.generate(
        8,
        (j) => civilDaysBetween(window[j].date, window[j + 1].date),
      ).any((d) => d != 1)) {
        continue;
      }
      final baseline = window
          .take(6)
          .map((l) => l.basalBodyTemp!)
          .reduce((a, b) => a > b ? a : b);
      if (window
          .skip(6)
          .every((l) => l.basalBodyTemp! >= baseline + 0.2 - 1e-9)) {
        return ThermalShiftResult(
          estimatedOvulationDate: DateTime(
            readings[i].date.year,
            readings[i].date.month,
            readings[i].date.day - 1,
            12,
          ),
          confirmationDate: civilDate(readings[i + 2].date),
        );
      }
    }
    return null;
  }

  bool isFertileWindowClosed(
    List<DailyLogEntity> logs, {
    required DateTime cycleStart,
    required DateTime at,
    DateTime? cycleEnd,
  }) {
    final result = detectThermalShift(
      logs.where((l) => !l.date.isAfter(at)).toList(),
      cycleStart: cycleStart,
      cycleEnd: cycleEnd,
    );
    return result != null && civilDaysBetween(result.confirmationDate, at) >= 0;
  }
}
