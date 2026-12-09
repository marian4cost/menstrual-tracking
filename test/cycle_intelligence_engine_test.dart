import 'package:flutter_test/flutter_test.dart';
import 'package:ciclo_viva/core/date_utils.dart';
import 'package:ciclo_viva/domain/entities/cycle_entity.dart';
import 'package:ciclo_viva/domain/entities/cycle_intelligence.dart';
import 'package:ciclo_viva/domain/entities/daily_log_entity.dart';
import 'package:ciclo_viva/domain/services/cycle_intelligence_engine.dart';

void main() {
  const engine = CycleIntelligenceEngine();
  final current = engine.predictCycle(
    startDate: DateTime(2026, 5, 1),
    history: [],
    logs: [],
  );
  test('educational index retains fractional resolution and bounds', () {
    final ovulation = current.predictedOvulationDate;
    expect(
      engine.calculateHourlyFertilityIndex(ovulation, ovulation).value,
      100,
    );
    expect(
      engine
          .calculateHourlyFertilityIndex(
            ovulation.subtract(const Duration(minutes: 30)),
            ovulation,
          )
          .value,
      lessThan(100),
    );
    expect(
      engine
          .calculateHourlyFertilityIndex(
            ovulation.add(const Duration(hours: 25)),
            ovulation,
          )
          .explanation,
      contains('não estima'),
    );
  });
  test('new reference bands and exact inclusive fertile window', () {
    final ovulation = current.predictedOvulationDate;
    for (final anchor in <int, double>{
      -121: 1.5,
      -120: 4,
      -72: 20,
      -24: 30,
      0: 33,
      24: 2,
      25: 1,
    }.entries) {
      final point = engine.calculateHourlyFertilityIndex(
        ovulation.add(Duration(hours: anchor.key)),
        ovulation,
      );
      expect(point.value, closeTo(anchor.value / 33 * 100, 1e-8));
      expect(
        point.isWithinReferenceWindow,
        anchor.key >= -120 && anchor.key <= 24,
      );
      expect(point.windowStart, ovulation.subtract(const Duration(hours: 120)));
      expect(point.windowEnd, ovulation.add(const Duration(hours: 24)));
    }
    final beforeBoundary = engine.calculateHourlyFertilityIndex(
      ovulation.subtract(const Duration(hours: 72, microseconds: 1)),
      ovulation,
    );
    expect(beforeBoundary.value, closeTo(15 / 33 * 100, 1e-8));
  });
  test('reference hormones follow preovulatory and mid-luteal peaks', () {
    CycleDayInsight at(DateTime date) =>
        engine.insightForDate(targetDate: date, cycle: current);
    final ovulation = current.predictedOvulationDate;
    final peak = at(ovulation.subtract(const Duration(hours: 30))).hormones;
    expect(peak.estrogen, closeTo(100, 1e-8));
    expect(peak.lh, closeTo(100, 1e-8));
    expect(at(ovulation).hormones.progesterone, 5);
    final lutealDuration = addCivilDays(
      current.startDate,
      current.cycleLength,
    ).difference(ovulation);
    final midpoint = ovulation.add(lutealDuration ~/ 2);
    expect(at(midpoint).hormones.progesterone, closeTo(100, 1e-8));
    final curve = engine.hormoneCurve(cycle: current);
    expect(curve.length, 28);
    for (final p in curve) {
      for (final value in [
        p.hormones.estrogen,
        p.hormones.progesterone,
        p.hormones.lh,
      ]) {
        expect(value, inInclusiveRange(0, 100));
      }
      expect(p.energy.relativeIndex, isNull);
    }
    expect(curve.first.phase, IntelligenceCyclePhase.menstrual);
    expect(() => at(DateTime(2026, 4, 30)), throwsArgumentError);
  });
  test('hormonal peaks adapt to the duration of a recorded luteal phase', () {
    final cycle = CycleEntity(
      id: 'short-luteal',
      startDate: DateTime(2026, 5, 1),
      endDate: DateTime(2026, 5, 29),
      predictedOvulationDate: DateTime(2026, 5, 15, 12),
      confirmedOvulationDate: DateTime(2026, 5, 19),
    );
    final peak = engine
        .insightForDate(targetDate: DateTime(2026, 5, 24), cycle: cycle)
        .hormones;
    final end = engine
        .insightForDate(targetDate: DateTime(2026, 5, 28, 23, 59), cycle: cycle)
        .hormones;
    expect(peak.progesterone, closeTo(100, 1e-8));
    expect(peak.estrogen, closeTo(55, 1e-8));
    expect(end.progesterone, closeTo(5, 1e-3));
  });
  test('flow records calibrate menstruation; spotting alone does not', () {
    final result = engine.insightForDate(
      targetDate: DateTime(2026, 5, 7),
      cycle: current,
      logs: [
        DailyLogEntity(
          date: DateTime(2026, 5, 7),
          flowIntensity: FlowIntensity.medium,
        ),
      ],
    );
    expect(result.phase, IntelligenceCyclePhase.menstrual);
  });
  final history = List.generate(
    4,
    (i) => CycleEntity(
      id: '$i',
      startDate: DateTime(2026, i + 1, 1),
      endDate: DateTime(2026, i + 2, 1),
      predictedOvulationDate: DateTime(2026, i + 1, 15),
    ),
  );
  final logs = <DailyLogEntity>[
    DailyLogEntity(date: DateTime(2026, 1, 1)),
    for (var i = 0; i < history.length; i++)
      DailyLogEntity(
        date: addCivilDays(history[i].endDate!, -2),
        symptoms: [i.isEven ? 'Cólica' : '  COLICAS  '],
      ),
  ];
  test('higher energy needs explicit recurrence on comparable cycle days', () {
    final energetic = [
      DailyLogEntity(date: DateTime(2026, 1, 1)),
      for (final past in history.take(3))
        DailyLogEntity(
          date: past.predictedOvulationDate,
          details: const DailyLogDetails(
            selections: {
              'moods': ['energetic'],
            },
          ),
        ),
      DailyLogEntity(
        date: history.last.predictedOvulationDate,
        moods: const ['Energética', 'Disposta'],
      ),
    ];
    EnergyInsight at(DateTime date, List<DailyLogEntity> observed) => engine
        .insightForDate(
          targetDate: date,
          cycle: current,
          history: history,
          logs: observed,
        )
        .energy;
    final day = current.predictedOvulationDate;
    final matching = at(day, energetic);
    expect(matching.hasRecurringHigherEnergy, isTrue);
    expect(matching.supportingCycles, 4);
    expect(matching.relativeIndex, 65);
    expect(
      at(addCivilDays(day, 3), energetic).hasRecurringHigherEnergy,
      isFalse,
    );
    final conflicting = [
      ...energetic,
      for (final past in history.take(2))
        DailyLogEntity(
          date: addCivilDays(past.predictedOvulationDate, 1),
          moods: const ['Pouca energia'],
        ),
    ];
    expect(at(day, conflicting).hasRecurringHigherEnergy, isFalse);
  });
  test('requires three completed observed cycles AND three months', () {
    final target = DateTime(2026, 5, 27);
    final insufficient = engine
        .insightForDate(
          targetDate: target,
          cycle: current,
          history: history.take(3).toList(),
          logs: logs,
        )
        .energy;
    expect(insufficient.hasSufficientObservations, isFalse);
    expect(insufficient.relativeIndex, isNull);
    final enough = engine
        .insightForDate(
          targetDate: target,
          cycle: current,
          history: history,
          logs: logs,
        )
        .energy;
    expect(enough.hasSufficientObservations, isTrue);
    expect(enough.supportingCycles, 4);
    expect(enough.suggestSlowingDown, isTrue);
    expect(enough.relativeIndex, 35);
  });
  test(
    'missing logs do not become symptom-free days or general energy scores',
    () {
      final sparse = engine
          .insightForDate(
            targetDate: DateTime(2026, 5, 10),
            cycle: current,
            history: history,
            logs: logs,
          )
          .energy;
      expect(sparse.relativeIndex, isNull);
      expect(sparse.suggestSlowingDown, isFalse);
      expect(sparse.message, contains('não indicam ausência'));
      final futureOnly = engine
          .insightForDate(
            targetDate: DateTime(2026, 5, 27),
            cycle: current,
            history: history,
            logs: [
              DailyLogEntity(date: DateTime(2026, 5, 26), symptoms: ['Fadiga']),
            ],
          )
          .energy;
      expect(futureOnly.hasSufficientObservations, isFalse);
    },
  );
  test(
    'low energy moods support recurrence without treating anxiety as energy',
    () {
      final moodLogs = [
        DailyLogEntity(date: DateTime(2026, 1, 1)),
        for (final c in history)
          DailyLogEntity(
            date: addCivilDays(c.endDate!, -1),
            moods: ['Pouca energia'],
          ),
      ];
      expect(
        engine
            .insightForDate(
              targetDate: DateTime(2026, 5, 27),
              cycle: current,
              history: history,
              logs: moodLogs,
            )
            .energy
            .suggestSlowingDown,
        isTrue,
      );
    },
  );
  test(
    'stable group selections support energy and do not double count cycles',
    () {
      final detailed = [
        DailyLogEntity(date: DateTime(2026, 1, 1)),
        for (final c in history)
          DailyLogEntity(
            date: addCivilDays(c.endDate!, -1),
            symptoms: ['Fadiga'],
            moods: ['Pouca energia'],
            details: const DailyLogDetails(
              selections: {
                'symptoms': ['cramps', 'fatigue'],
                'moods': ['low_energy'],
              },
            ),
          ),
      ];
      final result = engine
          .insightForDate(
            targetDate: DateTime(2026, 5, 27),
            cycle: current,
            history: history,
            logs: detailed,
          )
          .energy;
      expect(result.supportingCycles, 4);
      expect(result.suggestSlowingDown, isTrue);
      final wrongGroup = [
        DailyLogEntity(date: DateTime(2026, 1, 1)),
        for (final c in history)
          DailyLogEntity(
            date: addCivilDays(c.endDate!, -1),
            details: const DailyLogDetails(
              selections: {
                'exercise': ['fatigue'],
              },
            ),
          ),
      ];
      expect(
        engine
            .insightForDate(
              targetDate: DateTime(2026, 5, 27),
              cycle: current,
              history: history,
              logs: wrongGroup,
            )
            .energy
            .suggestSlowingDown,
        isFalse,
      );
    },
  );
}
