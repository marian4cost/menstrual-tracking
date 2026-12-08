import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ciclo_viva/data/local/app_database.dart';
import 'package:ciclo_viva/data/repositories/local_cycle_repository.dart';
import 'package:ciclo_viva/domain/entities/daily_log_entity.dart';

void main() {
  late AppDatabase database;
  late LocalCycleRepository repository;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = LocalCycleRepository(database);
  });
  tearDown(() => database.close());

  test(
    'watch emits logs and recalculated cycle together after commit',
    () async {
      final snapshots = StreamIterator(repository.watchData());
      expect(await snapshots.moveNext(), isTrue);
      expect(snapshots.current.cycles, isEmpty);
      await repository.saveLog(
        DailyLogEntity(
          date: DateTime(2026, 9, 1),
          flowIntensity: FlowIntensity.medium,
          lhTestResult: LhTestResult.peak,
          biomarkerRecordedAt: DateTime(2026, 9, 1, 9),
        ),
      );
      expect(
        await snapshots.moveNext().timeout(const Duration(seconds: 5)),
        isTrue,
      );
      expect(snapshots.current.logs.single.lhTestResult, LhTestResult.peak);
      expect(
        snapshots.current.cycles.single.predictedOvulationDate,
        DateTime(2026, 9, 2, 15),
      );
      await snapshots.cancel();
    },
  );

  test(
    'retroactive period edits move starts and preserve the complete daily log',
    () async {
      final date = DateTime(2026, 10, 5);
      await repository.saveLog(
        DailyLogEntity(
          date: date,
          notes: 'Preservar',
          flowIntensity: FlowIntensity.light,
          cervicalMucus: CervicalMucus.eggWhite,
          basalBodyTemp: 36.4,
          intercourse: Intercourse.protected,
          symptoms: ['Cólica'],
          moods: ['Calma'],
          lhTestResult: LhTestResult.positive,
        ),
      );
      await repository.setPeriodDays({DateTime(2026, 10, 4): true});
      var data = await repository.watchData().first;
      expect(data.cycles.single.startDate, DateTime(2026, 10, 4));
      await repository.setPeriodDays({
        DateTime(2026, 10, 4): false,
        date: false,
      });
      data = await repository.watchData().first;
      expect(data.cycles, isEmpty);
      final log = data.logs.singleWhere((log) => log.date == date);
      expect(log.notes, 'Preservar');
      expect(log.basalBodyTemp, 36.4);
      expect(log.symptoms, ['Cólica']);
      expect(log.moods, ['Calma']);
      expect(log.intercourse, Intercourse.protected);
      expect(log.lhTestResult, LhTestResult.positive);
      expect(log.cervicalMucus, CervicalMucus.eggWhite);
    },
  );

  test(
    'spotting and short bleeding pauses do not create extra cycles',
    () async {
      await repository.saveLog(
        DailyLogEntity(
          date: DateTime(2026, 9, 1),
          flowIntensity: FlowIntensity.spotting,
        ),
      );
      expect((await repository.watchData().first).cycles, isEmpty);
      await repository.setPeriodDays({
        DateTime(2026, 9, 2): true,
        DateTime(2026, 9, 4): true,
        DateTime(2026, 9, 8): true,
        DateTime(2026, 9, 30): true,
      });
      final data = await repository.watchData().first;
      expect(data.cycles.map((cycle) => cycle.startDate), [
        DateTime(2026, 9, 2),
        DateTime(2026, 9, 30),
      ]);
      expect(data.cycles.first.cycleLength, 28);
    },
  );

  test(
    'onboarding, logs and predictions are one durable consistent snapshot',
    () async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      await repository.completeOnboarding(
        CycleProfile(
          lastPeriodStart: today,
          averageCycleLength: 30,
          averageBleedingLength: 5,
          goal: CycleGoal.trackCycle,
        ),
      );
      var data = await repository.watchData().first;
      expect(data.profile?.averageCycleLength, 30);
      expect(data.logs, hasLength(1));
      expect(data.cycles.single.startDate, today);
      expect(data.cycles.single.cycleLength, 30);
      final recorded = DateTime(now.year, now.month, now.day, 9);
      await repository.saveLog(
        DailyLogEntity(
          date: today,
          flowIntensity: FlowIntensity.medium,
          lhTestResult: LhTestResult.peak,
          biomarkerRecordedAt: recorded,
        ),
      );
      data = await repository.watchData().first;
      expect(data.logs.single.lhTestResult, LhTestResult.peak);
      expect(
        data.cycles.single.predictedOvulationDate,
        recorded.add(const Duration(hours: 30)),
      );
      expect(await database.select(database.cycleRows).get(), hasLength(1));
      expect(await database.select(database.appSettings).get(), hasLength(1));
    },
  );
}
