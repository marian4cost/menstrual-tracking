import 'package:ciclo_viva/presentation/providers/cycle_providers.dart';
import 'package:ciclo_viva/presentation/providers/cycle_view.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final january = DateTime(2026, 1, 1);
  final february = DateTime(2026, 2, 1);
  final ovulation = DateTime(2026, 2, 14, 12);
  final previous = CycleEntity(
    id: 'previous',
    startDate: january,
    endDate: february,
    predictedOvulationDate: DateTime(2026, 1, 17, 12),
    cycleLength: 31,
  );
  final active = CycleEntity(
    id: 'active',
    startDate: february,
    predictedOvulationDate: ovulation,
  );
  final view = CycleView(
    LocalCycleData(
      profile: CycleProfile(
        lastPeriodStart: february,
        averageCycleLength: 28,
        averageBleedingLength: 3,
        goal: CycleGoal.trackCycle,
      ),
      cycles: [previous, active],
      logs: [
        DailyLogEntity(date: february, flowIntensity: FlowIntensity.medium),
        DailyLogEntity(
          date: DateTime(2026, 2, 2),
          flowIntensity: FlowIntensity.spotting,
        ),
      ],
    ),
  );

  test('historical dates respect the exclusive end of each recorded cycle', () {
    expect(view.cycleOn(DateTime(2025, 12, 31)), isNull);
    expect(view.cycleOn(DateTime(2026, 1, 31, 23, 59))?.id, previous.id);
    expect(view.cycleOn(february)?.id, active.id);
  });

  test('observed flow, spotting, and forecast markers remain distinct', () {
    expect(view.phaseOn(february), CyclePhase.period);
    expect(view.phaseOn(DateTime(2026, 2, 2)), CyclePhase.follicular);
    expect(view.phaseOn(DateTime(2026, 3, 1)), CyclePhase.predictedPeriod);
    expect(view.phaseOn(DateTime(2026, 3, 3)), CyclePhase.predictedPeriod);
    expect(view.phaseOn(DateTime(2026, 3, 4)), CyclePhase.follicular);
    expect(view.logOn(DateTime(2026, 3, 1)), isNull);
  });

  test(
    'ovulation, surrounding fertile days, and luteal days use local dates',
    () {
      expect(view.phaseOn(DateTime(2026, 2, 8)), CyclePhase.follicular);
      expect(view.phaseOn(DateTime(2026, 2, 9)), CyclePhase.fertile);
      expect(view.phaseOn(ovulation), CyclePhase.ovulation);
      expect(view.phaseOn(DateTime(2026, 2, 15)), CyclePhase.fertile);
      expect(view.phaseOn(DateTime(2026, 2, 16)), CyclePhase.luteal);
    },
  );

  test(
    'daily graph samples 00 through 23 without smoothing away the cutoff',
    () {
      final points = view.hours(ovulation, active);
      expect(
        points.map((point) => point.dateTime.hour),
        orderedEquals(List.generate(24, (hour) => hour)),
      );
      expect(points[12].probabilityPercentage, 33.0);
      expect(points[13].probabilityPercentage, lessThan(15.0));
      expect(points.first.hoursFromOvulation, -12.0);
    },
  );
}
