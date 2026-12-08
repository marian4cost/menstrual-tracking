import 'package:ciclo_viva/core/date_utils.dart';
import 'package:ciclo_viva/main.dart';
import 'package:ciclo_viva/presentation/providers/cycle_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  testWidgets('cycle dashboard and charts fit a narrow phone viewport', (
    tester,
  ) async {
    await initializeDateFormatting('pt_BR');
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final now = DateTime.now();
    final start = addCivilDays(now, -10);
    final before = addCivilDays(start, -28);
    final data = LocalCycleData(
      profile: CycleProfile(
        lastPeriodStart: start,
        averageCycleLength: 28,
        averageBleedingLength: 5,
        goal: CycleGoal.trackCycle,
      ),
      cycles: [
        CycleEntity(
          id: 'past',
          startDate: before,
          endDate: start,
          predictedOvulationDate: addCivilDays(before, 13),
        ),
        CycleEntity(
          id: 'current',
          startDate: start,
          predictedOvulationDate: addCivilDays(start, 13),
        ),
      ],
      logs: [
        for (var i = 0; i < 7; i++)
          DailyLogEntity(
            date: addCivilDays(start, i),
            basalBodyTemp: 36.1 + i * .05,
          ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cycleDataProvider.overrideWith((ref) => Stream.value(data)),
        ],
        child: const LumeApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Seu ciclo hoje'), findsOneWidget);

    final trend = find.text('Tendência de concepção');
    await tester.scrollUntilVisible(
      trend,
      130,
      scrollable: find.byType(Scrollable).first,
    );
    expect(trend, findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Análises'));
    await tester.pumpAndSettle();
    final temperature = find.text('Temperatura e fertilidade');
    await tester.scrollUntilVisible(
      temperature,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(temperature, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
