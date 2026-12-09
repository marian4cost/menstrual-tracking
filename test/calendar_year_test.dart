import 'package:ciclo_viva/core/theme/app_theme.dart';
import 'package:ciclo_viva/presentation/providers/cycle_providers.dart';
import 'package:ciclo_viva/presentation/screens/calendar_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:table_calendar/table_calendar.dart';

void main() {
  Future<void> openCalendar(WidgetTester tester) async {
    await initializeDateFormatting('pt_BR');
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, 1);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cycleDataProvider.overrideWith(
            (ref) => Stream.value(
              LocalCycleData(
                profile: CycleProfile(
                  lastPeriodStart: start,
                  averageCycleLength: 28,
                  averageBleedingLength: 5,
                  goal: CycleGoal.trackCycle,
                ),
                cycles: [
                  CycleEntity(
                    id: 'current',
                    startDate: start,
                    predictedOvulationDate: DateTime(
                      start.year,
                      start.month,
                      14,
                      12,
                    ),
                  ),
                ],
                logs: [
                  DailyLogEntity(
                    date: start,
                    flowIntensity: FlowIntensity.medium,
                  ),
                ],
              ),
            ),
          ),
          clockProvider.overrideWith((ref) => Stream.value(today)),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: CalendarScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('year grid exposes twelve months and opens the selected month', (
    tester,
  ) async {
    await openCalendar(tester);
    await tester.tap(find.text('Ano'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('calendar-year-grid')), findsOneWidget);
    final grid = tester.widget<GridView>(
      find.byKey(const ValueKey('calendar-year-grid')),
    );
    expect(grid.childrenDelegate.estimatedChildCount, 12);
    await tester.tap(find.byKey(const ValueKey('calendar-month-2')));
    await tester.pumpAndSettle();
    expect(find.byType(TableCalendar<void>), findsOneWidget);
    expect(
      tester
          .widget<TableCalendar<void>>(find.byType(TableCalendar<void>))
          .focusedDay
          .month,
      2,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('year navigation and batch editing preserve selected year', (
    tester,
  ) async {
    await openCalendar(tester);
    await tester.tap(find.text('Ano'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Próximo ano'));
    await tester.pumpAndSettle();
    expect(find.text('${DateTime.now().year + 1}'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('calendar-month-1')));
    await tester.pumpAndSettle();
    final calendar = tester.widget<TableCalendar<void>>(
      find.byType(TableCalendar<void>),
    );
    expect(calendar.focusedDay.year, DateTime.now().year + 1);
    await tester.ensureVisible(find.text('Editar menstruação'));
    await tester.tap(find.text('Editar menstruação'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Toque em dias de hoje ou anteriores para marcar ou desmarcar o fluxo.',
      ),
      findsOneWidget,
    );
    expect(find.text('Salvar dias (0)'), findsOneWidget);
    var editing = tester.widget<TableCalendar<void>>(
      find.byType(TableCalendar<void>),
    );
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    editing.onDaySelected!(tomorrow, tomorrow);
    await tester.pumpAndSettle();
    expect(find.text('Salvar dias (0)'), findsOneWidget);
    editing = tester.widget<TableCalendar<void>>(
      find.byType(TableCalendar<void>),
    );
    final today = DateTime.now();
    editing.onDaySelected!(today, today);
    await tester.pumpAndSettle();
    expect(find.text('Salvar dias (1)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('annual view fits a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await openCalendar(tester);
    await tester.tap(find.text('Ano'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('calendar-year-grid')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
