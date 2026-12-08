import 'dart:io';

import 'package:ciclo_viva/data/local/app_database.dart';
import 'package:ciclo_viva/data/repositories/local_cycle_repository.dart';
import 'package:ciclo_viva/domain/entities/daily_log_entity.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late _StorageFixture fixture;

  setUp(() async {
    fixture = await _StorageFixture.create();
    addTearDown(fixture.dispose);
    await fixture.open();
  });

  test(
    'file reopening restores profile, logs, timestamps and predictions',
    () async {
      final start = DateTime(2026, 9, 1);
      final measured = DateTime(2026, 9, 13, 8, 45);
      await fixture.repository.completeOnboarding(
        CycleProfile(
          lastPeriodStart: start,
          averageCycleLength: 30,
          averageBleedingLength: 4,
          goal: CycleGoal.conceive,
        ),
      );
      await fixture.repository.saveLog(
        DailyLogEntity(
          date: measured,
          cervicalMucus: CervicalMucus.eggWhite,
          lhTestResult: LhTestResult.peak,
          basalBodyTemp: 36.45,
          intercourse: Intercourse.unprotected,
          symptoms: const ['Cólica', 'Sensibilidade'],
          moods: const ['Calma'],
          notes: 'Fixture SQLite — conteúdo privado fictício.',
          biomarkerRecordedAt: measured,
        ),
      );
      final before = await fixture.repository.watchData().first;
      await fixture.reopen();
      final restored = await fixture.repository.watchData().first;

      expect(await fixture.file.exists(), isTrue);
      expect(restored.profile?.toJson(), before.profile?.toJson());
      expect(restored.logs, hasLength(before.logs.length));
      final log = restored.logs.singleWhere(
        (log) => log.date == DateTime(2026, 9, 13),
      );
      expect(log.biomarkerRecordedAt, measured);
      expect(log.cervicalMucus, CervicalMucus.eggWhite);
      expect(log.lhTestResult, LhTestResult.peak);
      expect(log.basalBodyTemp, 36.45);
      expect(log.intercourse, Intercourse.unprotected);
      expect(log.symptoms, ['Cólica', 'Sensibilidade']);
      expect(log.moods, ['Calma']);
      expect(log.notes, 'Fixture SQLite — conteúdo privado fictício.');
      expect(restored.cycles.single.id, before.cycles.single.id);
      expect(restored.cycles.single.startDate, start);
      expect(
        restored.cycles.single.predictedOvulationDate,
        before.cycles.single.predictedOvulationDate,
      );
      expect(restored.cycles.single.lhBasedOvulation, isTrue);
      expect(
        restored.cycles.single.cycleLength,
        before.cycles.single.cycleLength,
      );
    },
  );

  test(
    'period removal survives reopening without resurrecting cycle fixtures',
    () async {
      final first = DateTime(2026, 8, 1);
      final second = DateTime(2026, 8, 29);
      await fixture.repository.saveLog(
        DailyLogEntity(
          date: first,
          flowIntensity: FlowIntensity.heavy,
          notes: 'Manter anotação',
        ),
      );
      await fixture.repository.setPeriodDays({second: true});
      expect((await fixture.repository.watchData().first).cycles, hasLength(2));
      await fixture.reopen();
      await fixture.repository.setPeriodDays({first: false, second: false});
      await fixture.reopen();

      final restored = await fixture.repository.watchData().first;
      expect(restored.cycles, isEmpty);
      expect(restored.logs, hasLength(2));
      expect(
        restored.logs.every((log) => log.flowIntensity == FlowIntensity.none),
        isTrue,
      );
      expect(restored.logs.first.notes, 'Manter anotação');
      expect(
        await fixture.database!.select(fixture.database!.cycleRows).get(),
        isEmpty,
      );
    },
  );

  test('fixture disposal removes its own SQLite file and sidecars', () async {
    await fixture.repository.setPeriodDays({DateTime(2026, 8, 1): true});
    final temporaryDirectory = fixture.directory;
    final databaseFile = fixture.file;
    expect(await databaseFile.exists(), isTrue);

    await fixture.dispose();

    expect(await databaseFile.exists(), isFalse);
    expect(await temporaryDirectory.exists(), isFalse);
    // addTearDown calls dispose again, proving cleanup is safe after this check.
  });
}

/// Always uses a newly allocated system-temp directory, never the app's store.
class _StorageFixture {
  _StorageFixture(this.directory)
    : file = File('${directory.path}${Platform.pathSeparator}fixture.sqlite');

  final Directory directory;
  final File file;
  AppDatabase? database;
  late LocalCycleRepository repository;

  static Future<_StorageFixture> create() async =>
      _StorageFixture(await Directory.systemTemp.createTemp('ciclo_viva_qa_'));

  Future<void> open() async {
    final opened = AppDatabase.forTesting(
      NativeDatabase(file),
    );
    database = opened;
    repository = LocalCycleRepository(opened);
    // Force connection startup so all setup errors are reported by this test.
    await opened.customSelect('SELECT 1').getSingle();
  }

  Future<void> reopen() async {
    await database?.close();
    database = null;
    await open();
  }

  Future<void> dispose() async {
    await database?.close();
    database = null;
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  }
}
