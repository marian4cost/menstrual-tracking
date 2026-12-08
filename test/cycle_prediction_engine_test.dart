import 'package:flutter_test/flutter_test.dart';

import 'package:ciclo_viva/core/date_utils.dart';
import 'package:ciclo_viva/domain/entities/cycle_entity.dart';
import 'package:ciclo_viva/domain/entities/daily_log_entity.dart';
import 'package:ciclo_viva/domain/entities/hourly_fertility_point.dart';
import 'package:ciclo_viva/domain/services/cycle_prediction_engine.dart';

void main() {
  const engine = CyclePredictionEngine();
  final start = DateTime(2026, 1, 1);

  test('hourly curve preserves anchors and fractional hour resolution', () {
    final anchors = <int, double>{
      -121: 1.5,
      -120: 4,
      -96: 10,
      -72: 16,
      -48: 22,
      -24: 30,
      0: 33,
      12: 8,
      24: 2,
      25: 1,
    };
    for (final anchor in anchors.entries) {
      final point = engine.calculateHourlyProbability(
        start.add(Duration(hours: anchor.key)),
        start,
      );
      expect(point.probabilityPercentage, closeTo(anchor.value, 1e-8));
    }
    final half = engine.calculateHourlyProbability(
      start.subtract(const Duration(minutes: 30)),
      start,
    );
    expect(half.hoursFromOvulation, -0.5);
    expect(half.fertilityLevel, FertilityLevel.peak);
    expect(
      engine
          .calculateHourlyProbability(
            start.add(const Duration(minutes: 1)),
            start,
          )
          .probabilityPercentage,
      lessThan(15),
    );
  });

  test('uses onboarding fallback until three valid historical cycles', () {
    final result = engine.predictCycle(
      startDate: start,
      history: [],
      logs: [],
      fallbackCycleLength: 32,
    );
    expect(result.cycleLength, 32);
    expect(result.endDate, isNull);
    expect(result.predictedOvulationDate, DateTime(2026, 1, 18, 12));
    expect(
      engine.predictCycle(startDate: start, history: [], logs: []).cycleLength,
      28,
    );
  });

  test(
    'weights recent valid history and excludes future and invalid lengths',
    () {
      CycleEntity cycle(int monthsAgo, int length) => CycleEntity(
        id: '$monthsAgo',
        startDate: DateTime(2026, 1 - monthsAgo, 1),
        predictedOvulationDate: start,
        cycleLength: length,
      );
      final result = engine.predictCycle(
        startDate: start,
        history: [
          cycle(1, 30),
          cycle(2, 28),
          cycle(3, 26),
          cycle(4, 90),
          cycle(-1, 40),
        ],
        logs: [],
      );
      expect(result.cycleLength, 29);
    },
  );

  test(
    'peak priority wins over newer positive and mucus; preserves actual hour',
    () {
      final result = engine.predictCycle(
        startDate: start,
        history: [],
        logs: [
          DailyLogEntity(
            date: DateTime(2026, 1, 10),
            lhTestResult: LhTestResult.peak,
            biomarkerRecordedAt: DateTime(2026, 1, 10, 8),
          ),
          DailyLogEntity(
            date: DateTime(2026, 1, 11),
            lhTestResult: LhTestResult.positive,
          ),
          DailyLogEntity(
            date: DateTime(2026, 1, 12),
            cervicalMucus: CervicalMucus.eggWhite,
          ),
          DailyLogEntity(
            date: DateTime(2025, 12, 31),
            lhTestResult: LhTestResult.peak,
          ),
        ],
      );
      expect(result.predictedOvulationDate, DateTime(2026, 1, 11, 14));
      final dateOnly = engine.predictCycle(
        startDate: start,
        history: [],
        logs: [
          DailyLogEntity(
            date: DateTime(2026, 1, 10),
            lhTestResult: LhTestResult.positive,
          ),
        ],
      );
      expect(dateOnly.predictedOvulationDate, DateTime(2026, 1, 11, 18));
    },
  );

  test('requires all three high readings above maximum of previous six', () {
    List<DailyLogEntity> logs(List<double> values) => List.generate(
      values.length,
      (i) => DailyLogEntity(
        date: addCivilDays(start, i),
        basalBodyTemp: values[i],
      ),
    );
    final valid = logs([36.3, 36.4, 36.3, 36.5, 36.4, 36.4, 36.7, 36.8, 36.7]);
    final shift = engine.detectThermalShift(valid, cycleStart: start)!;
    expect(shift.estimatedOvulationDate, DateTime(2026, 1, 6, 12));
    expect(shift.confirmationDate, DateTime(2026, 1, 9));
    expect(
      engine.isFertileWindowClosed(
        valid,
        cycleStart: start,
        at: DateTime(2026, 1, 8),
      ),
      isFalse,
    );
    expect(
      engine.isFertileWindowClosed(
        valid,
        cycleStart: start,
        at: DateTime(2026, 1, 9),
      ),
      isTrue,
    );
    expect(
      engine.detectThermalShift(
        logs([36.3, 36.4, 36.3, 36.5, 36.4, 36.4, 36.7, 36.6, 36.7]),
        cycleStart: start,
      ),
      isNull,
    );
    expect(
      engine.detectThermalShift(valid, cycleStart: DateTime(2026, 1, 2)),
      isNull,
    );
    final missingDay = [...valid]..removeAt(3);
    expect(engine.detectThermalShift(missingDay, cycleStart: start), isNull);
  });

  test('thermal estimate overrides biomarkers and calibrates luteal phase from history', () {
    final history = List.generate(
      3,
      (i) => CycleEntity(
        id: '$i',
        startDate: DateTime(2025, 12 - i, 1),
        endDate: DateTime(2025, 12 - i, 29),
        predictedOvulationDate: start,
        confirmedOvulationDate: DateTime(2025, 12 - i, 15),
      ),
    );
    expect(
      engine
          .predictCycle(startDate: start, history: history, logs: [])
          .lutealPhaseLength,
      13,
    );
    final logs = List.generate(
      9,
      (i) => DailyLogEntity(
        date: addCivilDays(start, i),
        basalBodyTemp: i < 6 ? 36.4 : 36.6,
        lhTestResult: i == 8 ? LhTestResult.peak : LhTestResult.notTested,
      ),
    );
    final result = engine.predictCycle(
      startDate: start,
      history: [],
      logs: logs,
    );
    expect(result.confirmedOvulationDate, DateTime(2026, 1, 6, 12));
    expect(result.predictedOvulationDate, result.confirmedOvulationDate);
  });

  test(
    'uses LH from completed cycles and still sees late active biomarkers',
    () {
      final historyStart = DateTime(2025, 12, 1);
      final historical = engine.predictCycle(
        startDate: historyStart,
        endDate: start,
        history: [],
        logs: [
          DailyLogEntity(
            date: DateTime(2025, 12, 17),
            lhTestResult: LhTestResult.peak,
          ),
        ],
      );
      expect(historical.endDate, start);
      expect(historical.lhBasedOvulation, isTrue);
      final active = engine.predictCycle(
        startDate: start,
        history: [historical],
        logs: [
          DailyLogEntity(
            date: DateTime(2026, 1, 30),
            lhTestResult: LhTestResult.positive,
          ),
        ],
      );
      expect(active.lutealPhaseLength, 13);
      expect(active.predictedOvulationDate, DateTime(2026, 1, 31, 18));
      expect(active.endDate, isNull);
    },
  );

  test('civil day arithmetic handles month and leap-year boundaries', () {
    expect(
      civilDaysBetween(DateTime(2024, 2, 28, 23), DateTime(2024, 3, 1, 1)),
      2,
    );
    expect(
      addCivilDays(DateTime(2024, 2, 28, 12), 2),
      DateTime(2024, 3, 1, 12),
    );
    expect(
      sameCivilDay(DateTime(2026, 1, 1, 1), DateTime(2026, 1, 1, 23)),
      isTrue,
    );
  });
}
