import 'package:ciclo_viva/core/date_utils.dart';
import 'package:ciclo_viva/data/local/app_database.dart';
import 'package:ciclo_viva/main.dart';
import 'package:ciclo_viva/presentation/providers/cycle_providers.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('planeja, registra sinais e edita o calendário no celular', (
    tester,
  ) async {
    final today = civilDate(DateTime.now());
    await initializeDateFormatting('pt_BR');
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(database)],
    );
    addTearDown(() async {
      container.dispose();
      await database.close();
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const LumeApp()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Início da última menstruação'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    final start = find.text('Começar');
    await _reveal(tester, start, 230);
    await tester.tap(start);
    await tester.pumpAndSettle();

    await _waitFor(
      tester,
      () => find.text('Seu ciclo hoje').evaluate().isNotEmpty,
      'onboarding saved',
    );
    final trend = find.text('Tendência de concepção');
    await _reveal(tester, trend, 200);
    expect(trend, findsOneWidget);

    final planner = find.text('Curvas hormonais e planejamento');
    await _reveal(tester, planner, 220);
    await tester.tap(planner);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Em 30 dias').hitTestable());
    await tester.pumpAndSettle();
    expect(find.textContaining('Ciclo projetado'), findsOneWidget);
    await _reveal(tester, find.text('Curvas hormonais ilustrativas'), 130);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    final register = find.text('Registro diário');
    await _reveal(tester, register, -170);
    await tester.tap(register);
    await tester.pumpAndSettle();

    final diary = find
        .descendant(
          of: find.byKey(const ValueKey('diary-groups')),
          matching: find.byType(Scrollable),
        )
        .first;
    await _searchDiary(tester, 'ioga');
    final yoga = find.byKey(const ValueKey('diary-exercise-yoga'));
    await _reveal(tester, yoga, 100, scrollable: diary);
    await tester.tap(yoga);
    await _waitFor(
      tester,
      () =>
          container
              .read(cycleDataProvider)
              .asData
              ?.value
              .logs
              .single
              .details
              ?.selections['exercise']
              ?.contains('yoga') ??
          false,
      'activity autosaved',
    );

    await tester.tap(find.byTooltip('Limpar busca'));
    await tester.pumpAndSettle();
    final peak = find.byKey(const ValueKey('diary-lh-peak'));
    await _reveal(tester, peak, 180, scrollable: diary);
    await tester.tap(peak);
    await tester.pumpAndSettle();
    final saveLog = find.text('Salvar meu registro');
    await _reveal(tester, saveLog, 160, scrollable: diary);
    await tester.tap(saveLog);
    await tester.pumpAndSettle();

    await _waitFor(
      tester,
      () =>
          container
              .read(cycleDataProvider)
              .asData
              ?.value
              .logs
              .single
              .lhTestResult ==
          LhTestResult.peak,
      'LH saved',
    );
    final saved = container.read(cycleDataProvider).requireValue;
    expect(saved.logs.single.lhTestResult, LhTestResult.peak);
    expect(saved.cycles.single.lhBasedOvulation, isTrue);
    expect(saved.cycles.single.endDate, isNull);

    await tester.tap(find.text('Calendário').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ano').hitTestable());
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('calendar-year-grid')), findsOneWidget);
    await tester.tap(find.text('Mês').hitTestable());
    await tester.pumpAndSettle();
    final cell = find.byKey(
      ValueKey('calendar-day-${today.toIso8601String()}'),
    );
    await tester.tap(cell.hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('Dia 1 do ciclo'), findsOneWidget);
    expect(find.text('Tendência de concepção'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    final editPeriod = find.text('Editar menstruação');
    await _reveal(tester, editPeriod, 150);
    await tester.tap(editPeriod);
    await tester.pumpAndSettle();
    await _reveal(tester, cell, -130);
    await tester.tap(cell.hitTestable());
    await tester.pumpAndSettle();
    final saveDays = find.text('Salvar dias (1)');
    await _reveal(tester, saveDays, 150);
    await tester.tap(saveDays);
    await tester.pumpAndSettle();
    await _waitFor(
      tester,
      () =>
          container.read(cycleDataProvider).asData?.value.cycles.isEmpty ??
          false,
      'flow removed',
    );
    final edited = container.read(cycleDataProvider).requireValue;
    expect(edited.logs.single.flowIntensity, FlowIntensity.none);
    expect(edited.logs.single.lhTestResult, LhTestResult.peak);
    expect(edited.logs.single.details!.selections['exercise'], ['yoga']);
    expect(edited.cycles, isEmpty);

    await tester.tap(find.text('Análises'));
    await tester.pumpAndSettle();
    expect(find.text('Análises do ciclo'), findsOneWidget);
    await tester.tap(find.byTooltip('Configurações e sobre'));
    await tester.pumpAndSettle();
    expect(find.text('Aviso médico'), findsOneWidget);
  });
}

Future<void> _searchDiary(WidgetTester tester, String value) async {
  final search = find.byKey(const ValueKey('diary-search'));
  await tester.enterText(search, value);
  await tester.pumpAndSettle();
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  expect(tester.widget<TextField>(search).controller!.text, value);
}

Future<void> _reveal(
  WidgetTester tester,
  Finder target,
  double delta, {
  Finder? scrollable,
}) async {
  await tester.scrollUntilVisible(
    target.hitTestable(),
    delta,
    scrollable: scrollable ?? find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  expect(target.hitTestable(), findsOneWidget);
}

Future<void> _waitFor(
  WidgetTester tester,
  bool Function() ready,
  String event,
) async {
  for (var attempt = 0; attempt < 25 && !ready(); attempt++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(ready(), isTrue, reason: event);
}
