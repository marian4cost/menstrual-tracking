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

  testWidgets('configura o diário, salva LH e edita fluxo no celular', (
    tester,
  ) async {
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
    await tester.scrollUntilVisible(start, 230);
    await tester.tap(start);
    await tester.pumpAndSettle();

    expect(find.text('Seu ciclo hoje'), findsOneWidget);
    final trend = find.text('Tendência de concepção');
    await tester.scrollUntilVisible(
      trend,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(trend, findsOneWidget);

    final register = find.text('Registro diário');
    await tester.scrollUntilVisible(
      register,
      -170,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(register);
    await tester.pumpAndSettle();
    final peak = find.text('Pico');
    await tester.scrollUntilVisible(peak, 200);
    await tester.tap(peak);
    await tester.pumpAndSettle();
    final saveLog = find.text('Salvar meu registro');
    await tester.scrollUntilVisible(saveLog, 280);
    await tester.tap(saveLog);
    await tester.pumpAndSettle();

    final saved = container.read(cycleDataProvider).requireValue;
    expect(saved.logs.single.lhTestResult, LhTestResult.peak);
    expect(saved.cycles.single.lhBasedOvulation, isTrue);
    expect(saved.cycles.single.endDate, isNull);

    await tester.tap(find.text('Calendário').last);
    await tester.pumpAndSettle();
    final today = civilDate(DateTime.now());
    final cell = find.byKey(
      ValueKey('calendar-day-${today.toIso8601String()}'),
    );
    await tester.tap(cell);
    await tester.pumpAndSettle();
    expect(find.text('Dia 1 do ciclo'), findsOneWidget);
    expect(find.text('Tendência de concepção'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    final editPeriod = find.text('Editar menstruação');
    await tester.scrollUntilVisible(
      editPeriod,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(editPeriod);
    await tester.pumpAndSettle();
    await tester.ensureVisible(cell);
    await tester.tap(cell);
    await tester.pumpAndSettle();
    final saveDays = find.text('Salvar dias (1)');
    await tester.scrollUntilVisible(
      saveDays,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(saveDays);
    await tester.pumpAndSettle();
    final edited = container.read(cycleDataProvider).requireValue;
    expect(edited.logs.single.flowIntensity, FlowIntensity.none);
    expect(edited.logs.single.lhTestResult, LhTestResult.peak);
    expect(edited.cycles, isEmpty);

    await tester.tap(find.text('Análises'));
    await tester.pumpAndSettle();
    expect(find.text('Análises do ciclo'), findsOneWidget);
    await tester.tap(find.byTooltip('Configurações e sobre'));
    await tester.pumpAndSettle();
    expect(find.text('Aviso médico'), findsOneWidget);
  });
}
