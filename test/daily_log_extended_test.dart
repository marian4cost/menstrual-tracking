import 'dart:convert';

import 'package:ciclo_viva/data/local/app_database.dart';
import 'package:ciclo_viva/data/repositories/local_cycle_repository.dart';
import 'package:ciclo_viva/domain/entities/daily_log_entity.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late LocalCycleRepository repository;
  final date = DateTime(2026, 12, 8);
  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = LocalCycleRepository(database);
  });
  tearDown(() => database.close());

  test('nine groups have distinct stable identifiers', () {
    expect(dailyLogCatalog, hasLength(9));
    expect(dailyLogCatalog.map((g) => g.id).toSet(), hasLength(9));
    for (final group in dailyLogCatalog) {
      expect(
        group.options.map((o) => o.id).toSet(),
        hasLength(group.options.length),
      );
    }
  });

  test('all groups and numeric values round trip through SQLite', () async {
    final selections = {
      for (final group in dailyLogCatalog)
        group.id: group.options.map((option) => option.id).toList(),
    };
    await repository.saveLog(
      DailyLogEntity(
        date: date,
        symptoms: const ['Cólica', 'Fadiga'],
        moods: const ['Calma'],
        basalBodyTemp: 36.5,
        details: DailyLogDetails(
          selections: selections,
          waterLiters: 2.5,
          weightKg: 62.3,
        ),
      ),
    );
    final log = (await repository.watchData().first).logs.single;
    expect(log.details!.selections, selections);
    expect(log.details!.waterLiters, 2.5);
    expect(log.details!.weightKg, 62.3);
    expect(log.basalBodyTemp, 36.5);
    expect(log.symptoms, ['Cólica', 'Fadiga']);
    expect(log.moods, ['Calma']);
    expect(log.cervicalMucus, CervicalMucus.eggWhite);
    await repository.setPeriodDays({date: true});
    expect(
      (await repository.watchData().first).logs.single.details!.selections,
      selections,
    );
  });

  test('v1 payload remains readable and gains v2 only when saved', () async {
    await database
        .into(database.dailyLogRows)
        .insert(
          DailyLogRowsCompanion.insert(
            date: date,
            payload: jsonEncode({
              'date': date.toIso8601String(),
              'flowIntensity': 'none',
              'cervicalMucus': 'eggWhite',
              'lhTestResult': 'notTested',
              'basalBodyTemp': null,
              'intercourse': 'none',
              'symptoms': ['Cólica'],
              'moods': ['Pouca energia'],
              'notes': 'Antigo',
            }),
          ),
        );
    final old = (await repository.watchData().first).logs.single;
    expect(old.details, isNull);
    expect(old.cervicalMucus, CervicalMucus.eggWhite);
    expect(old.symptoms, ['Cólica']);
    await repository.saveLog(old);
    final payload = jsonDecode(
      (await database.select(database.dailyLogRows).getSingle()).payload,
    );
    expect(payload['payloadVersion'], 2);
    expect((await repository.watchData().first).logs.single.moods, [
      'Pouca energia',
    ]);
    expect(database.schemaVersion, 1);
  });

  test(
    'legacy editor preserves extras, explicit empty details clears them',
    () async {
      await repository.saveLog(
        DailyLogEntity(
          date: date,
          details: const DailyLogDetails(
            selections: {
              'discharge': ['egg_white'],
              'exercise': ['yoga'],
            },
            waterLiters: 2,
          ),
        ),
      );
      await repository.saveLog(
        DailyLogEntity(
          date: date,
          cervicalMucus: CervicalMucus.eggWhite,
          notes: 'Edição antiga',
        ),
      );
      var log = (await repository.watchData().first).logs.single;
      expect(log.details!.waterLiters, 2);
      expect(log.details!.selections['exercise'], ['yoga']);
      expect(log.cervicalMucus, CervicalMucus.eggWhite);
      await repository.saveLog(
        DailyLogEntity(
          date: date,
          details: const DailyLogDetails(selections: {'discharge': []}),
        ),
      );
      log = (await repository.watchData().first).logs.single;
      expect(log.details!.waterLiters, isNull);
      expect(log.cervicalMucus, CervicalMucus.none);
    },
  );

  test(
    'grouped flow and LH reach prediction engine with positive priority',
    () async {
      final recorded = DateTime(2026, 12, 8, 9);
      await repository.saveLog(
        DailyLogEntity(
          date: date,
          biomarkerRecordedAt: recorded,
          details: const DailyLogDetails(
            selections: {
              'flow': ['light'],
              'tests': ['lh_positive', 'lh_negative', 'pregnancy_negative'],
              'sex_libido': ['protected', 'high_libido'],
            },
          ),
        ),
      );
      var data = await repository.watchData().first;
      expect(data.logs.single.flowIntensity, FlowIntensity.light);
      expect(data.logs.single.lhTestResult, LhTestResult.positive);
      expect(data.logs.single.intercourse, Intercourse.protected);
      expect(data.cycles.single.startDate, date);
      expect(
        data.cycles.single.predictedOvulationDate,
        recorded.add(const Duration(hours: 30)),
      );
      await repository.saveLog(
        DailyLogEntity(
          date: date,
          flowIntensity: FlowIntensity.medium,
          lhTestResult: LhTestResult.negative,
          intercourse: Intercourse.unprotected,
        ),
      );
      data = await repository.watchData().first;
      final selections = data.logs.single.details!.selections;
      expect(selections['flow'], ['medium']);
      expect(selections['tests'], ['pregnancy_negative', 'lh_negative']);
      expect(selections['sex_libido'], ['high_libido', 'unprotected']);
      expect(data.logs.single.lhTestResult, LhTestResult.negative);
    },
  );

  test(
    'pregnancy alone preserves explicit LH and positive chips preserve peak',
    () async {
      await repository.saveLog(
        DailyLogEntity(
          date: date,
          lhTestResult: LhTestResult.peak,
          details: const DailyLogDetails(
            selections: {
              'tests': ['pregnancy_positive'],
            },
          ),
        ),
      );
      expect(
        (await repository.watchData().first).logs.single.lhTestResult,
        LhTestResult.peak,
      );
      await repository.saveLog(
        DailyLogEntity(
          date: date,
          lhTestResult: LhTestResult.peak,
          details: const DailyLogDetails(
            selections: {
              'tests': ['lh_positive', 'pregnancy_positive'],
            },
          ),
        ),
      );
      expect(
        (await repository.watchData().first).logs.single.lhTestResult,
        LhTestResult.peak,
      );
    },
  );

  test(
    'bulk flow edits and onboarding update catalog and legacy flow',
    () async {
      await repository.saveLog(
        DailyLogEntity(
          date: date,
          details: const DailyLogDetails(
            selections: {
              'flow': ['light'],
              'exercise': ['walking'],
            },
            waterLiters: 1.5,
          ),
        ),
      );

      await repository.setPeriodDays({date: false});
      var data = await repository.watchData().first;
      expect(data.cycles, isEmpty);
      expect(data.logs.single.flowIntensity, FlowIntensity.none);
      expect(data.logs.single.details!.selections['flow'], isEmpty);

      await repository.completeOnboarding(
        CycleProfile(
          lastPeriodStart: date,
          averageCycleLength: 28,
          averageBleedingLength: 5,
          goal: CycleGoal.trackCycle,
        ),
      );
      data = await repository.watchData().first;
      final log = data.logs.single;
      expect(data.cycles.single.startDate, date);
      expect(log.flowIntensity, FlowIntensity.medium);
      expect(log.details!.selections['flow'], ['medium']);
      expect(log.details!.selections['exercise'], ['walking']);
      expect(log.details!.waterLiters, 1.5);
    },
  );

  test('invalid metrics fail before persistence', () async {
    for (final value in [
      -1.0,
      double.nan,
      double.infinity,
      double.negativeInfinity,
    ]) {
      for (final log in [
        DailyLogEntity(date: date, basalBodyTemp: value),
        DailyLogEntity(
          date: date,
          details: DailyLogDetails(waterLiters: value),
        ),
        DailyLogEntity(
          date: date,
          details: DailyLogDetails(weightKg: value),
        ),
      ]) {
        await expectLater(repository.saveLog(log), throwsArgumentError);
      }
    }
    expect((await repository.watchData().first).logs, isEmpty);
    await repository.saveLog(
      DailyLogEntity(
        date: date,
        basalBodyTemp: 0,
        details: const DailyLogDetails(waterLiters: 0, weightKg: 0),
      ),
    );
    expect(
      (await repository.watchData().first).logs.single.details!.waterLiters,
      0,
    );
  });
}
