import 'dart:async';

import 'package:ciclo_viva/core/date_utils.dart';
import 'package:ciclo_viva/core/theme/app_theme.dart';
import 'package:ciclo_viva/data/local/app_database.dart';
import 'package:ciclo_viva/presentation/providers/cycle_providers.dart';
import 'package:ciclo_viva/presentation/screens/daily_log_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _DiaryRepository extends LocalCycleRepository {
  _DiaryRepository(super.database, List<DailyLogEntity> initial)
    : logs = {for (final log in initial) civilDate(log.date): log};
  final Map<DateTime, DailyLogEntity> logs;
  final updates = StreamController<LocalCycleData>.broadcast();
  final writes = <DailyLogEntity>[];
  bool fail = false;

  LocalCycleData get data =>
      LocalCycleData(profile: null, cycles: [], logs: logs.values.toList());
  @override
  Stream<LocalCycleData> watchData() async* {
    yield data;
    yield* updates.stream;
  }

  @override
  Future<void> saveLog(DailyLogEntity log) async {
    if (fail) throw StateError('offline database error');
    writes.add(log);
    logs[civilDate(log.date)] = log;
    updates.add(data);
  }
}

void main() {
  final day = civilDate(DateTime.now());
  late AppDatabase database;
  late _DiaryRepository repository;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = _DiaryRepository(database, [
      DailyLogEntity(
        date: day,
        cervicalMucus: CervicalMucus.dry,
        basalBodyTemp: 36.45,
        notes: 'Registro anterior',
        symptoms: const ['Cólica', 'Sinal personalizado'],
        moods: const ['Sensível'],
        details: const DailyLogDetails(
          selections: {
            'future_group': ['keep_me'],
          },
          waterLiters: 1.2,
          weightKg: 61.5,
        ),
      ),
    ]);
  });
  tearDown(() async {
    await repository.updates.close();
    await database.close();
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [cycleRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(
          theme: AppTheme.light,
          home: DailyLogScreen(date: day),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> search(WidgetTester tester, String query) async {
    await tester.enterText(find.byKey(const ValueKey('diary-search')), query);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'accent-insensitive search and instant chip save preserve legacy fields',
    (tester) async {
      await open(tester);
      await search(tester, 'colicas');
      final cramps = find.byKey(const ValueKey('diary-symptoms-cramps'));
      expect(cramps, findsOneWidget);
      expect(tester.widget<FilterChip>(cramps).selected, isTrue);
      await search(tester, 'feliz');
      await tester.tap(find.byKey(const ValueKey('diary-moods-happy')));
      await tester.pumpAndSettle();
      final saved = repository.logs[day]!;
      expect(saved.moods, containsAll(['Feliz', 'Sensível']));
      expect(saved.symptoms, ['Cólica', 'Sinal personalizado']);
      expect(saved.cervicalMucus, CervicalMucus.dry);
      expect(saved.notes, 'Registro anterior');
      expect(saved.basalBodyTemp, 36.45);
      expect(saved.details!.selections['future_group'], ['keep_me']);
      expect(saved.details!.waterLiters, 1.2);
      expect(saved.details!.weightKg, 61.5);
      await search(tester, 'sensivel');
      expect(find.text('Sensível'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('day navigation flushes pending text to its original date', (
    tester,
  ) async {
    await open(tester);
    await search(tester, 'notas');
    await tester.enterText(
      find.byKey(const ValueKey('diary-notes')),
      'Antes de mudar de dia',
    );
    await tester.tap(find.byTooltip('Dia anterior'));
    await tester.pumpAndSettle();
    expect(repository.logs[day]!.notes, 'Antes de mudar de dia');
    expect(find.text('Hoje'), findsNothing);
    await search(tester, 'agua');
    await tester.enterText(find.byKey(const ValueKey('diary-water')), '2,3');
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(repository.logs[addCivilDays(day, -1)]!.details!.waterLiters, 2.3);
    expect(repository.logs[day]!.details!.waterLiters, 1.2);
  });

  testWidgets('failed autosave stays on the day and retry persists LH peak', (
    tester,
  ) async {
    await open(tester);
    repository.fail = true;
    await search(tester, 'pico');
    await tester.tap(find.byKey(const ValueKey('diary-lh-peak')));
    await tester.pumpAndSettle();
    expect(
      find.text('Não foi possível salvar. Seus ajustes continuam aqui.'),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Dia anterior'));
    await tester.pumpAndSettle();
    expect(find.text('Hoje'), findsOneWidget);
    repository.fail = false;
    await tester.tap(find.text('Tentar salvar'));
    await tester.pumpAndSettle();
    expect(repository.logs[day]!.lhTestResult, LhTestResult.peak);
    expect(repository.logs[day]!.details!.selections['tests'], ['lh_positive']);
    expect(find.text('Pendente'), findsNothing);
  });

  testWidgets('invalid numeric input blocks navigation and can be corrected', (
    tester,
  ) async {
    await open(tester);
    await search(tester, 'agua');
    await tester.enterText(find.byKey(const ValueKey('diary-water')), '-2');
    await tester.tap(find.byTooltip('Dia anterior'));
    await tester.pumpAndSettle();
    expect(find.text('Hoje'), findsOneWidget);
    expect(repository.logs[day]!.details!.waterLiters, 1.2);
    await tester.enterText(find.byKey(const ValueKey('diary-water')), '2.5');
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(repository.logs[day]!.details!.waterLiters, 2.5);
    await tester.tap(find.byTooltip('Dia anterior'));
    await tester.pumpAndSettle();
    expect(find.text('Hoje'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
