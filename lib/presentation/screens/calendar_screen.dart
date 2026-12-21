import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../core/date_utils.dart';
import '../../core/theme/app_theme.dart';
import '../providers/cycle_providers.dart';
import '../providers/cycle_view.dart';
import '../widgets/fertility_trend.dart';
import '../widgets/phase_colors.dart';
import 'daily_log_screen.dart';

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => CalendarScreenState();
}

class CalendarScreenState extends ConsumerState<CalendarScreen> {
  DateTime _focus = civilDate(DateTime.now());
  DateTime? _selected;
  bool _editing = false;
  bool _yearView = false;
  bool _saving = false;
  final _edits = <DateTime, bool>{};

  void startPeriodEdit(DateTime date) {
    setState(() {
      _focus = civilDate(date);
      _selected = _focus;
      if (!_editing) _edits.clear();
      _editing = true;
      _yearView = false;
    });
  }

  void _cancelEdit() {
    setState(() {
      _edits.clear();
      _editing = false;
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(cycleRepositoryProvider).setPeriodDays(Map.of(_edits));
      if (!mounted) return;
      _cancelEdit();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Menstruação atualizada.')));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível salvar os dias.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _select(
    DateTime selected,
    DateTime focused,
    CycleView view,
    DateTime now,
  ) {
    final date = civilDate(selected);
    if (_saving) return;
    setState(() {
      _focus = civilDate(focused);
      _selected = date;
      if (_editing && !date.isAfter(civilDate(now))) {
        final previous = view.isMenstrual(date);
        if (_edits.containsKey(date)) {
          _edits.remove(date);
        } else {
          _edits[date] = !previous;
        }
      }
    });
    if (!_editing) {
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (context) => _DayDetails(day: date),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(cycleDataProvider).asData?.value;
    if (data == null) return const SizedBox.shrink();
    final now = ref.watch(clockProvider).asData?.value ?? DateTime.now();
    final view = CycleView(data);
    final theme = Theme.of(context);
    final type = theme.textTheme;
    final focusedDay = _selected ?? civilDate(now);
    final showDaySummary =
        !_editing &&
        focusedDay.year == _focus.year &&
        focusedDay.month == _focus.month;
    return ListView(
      key: const PageStorageKey('lume-calendar'),
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
      children: [
        Row(
          children: [
            Expanded(child: Text('Calendário', style: type.headlineMedium)),
            TextButton.icon(
              onPressed: _saving
                  ? null
                  : _editing
                  ? _cancelEdit
                  : () => setState(() {
                      _focus = civilDate(now);
                      _selected = _focus;
                    }),
              icon: Icon(
                _editing ? Icons.close : Icons.today_outlined,
                size: 17,
              ),
              label: Text(_editing ? 'Cancelar' : 'Hoje'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SegmentedButton<bool>(
          style: SegmentedButton.styleFrom(
            selectedBackgroundColor: AppTheme.lavender,
            selectedForegroundColor: AppTheme.plum,
            side: const BorderSide(color: AppTheme.border),
          ),
          segments: const [
            ButtonSegment(
              value: false,
              label: Text('Mês'),
              icon: Icon(Icons.calendar_month),
            ),
            ButtonSegment(
              value: true,
              label: Text('Ano'),
              icon: Icon(Icons.grid_view),
            ),
          ],
          selected: {_yearView},
          onSelectionChanged: _saving
              ? null
              : (value) => setState(() => _yearView = value.single),
        ),
        const SizedBox(height: 12),
        if (_yearView)
          _YearCalendar(
            year: _focus.year,
            view: view,
            now: now,
            onYearChanged: (year) =>
                setState(() => _focus = DateTime(year, _focus.month)),
            onMonthSelected: (month) => setState(() {
              _focus = DateTime(_focus.year, month);
              _yearView = false;
            }),
          )
        else
          Card(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(7, 5, 7, 10),
                  child: LayoutBuilder(
                    builder: (context, constraints) => Align(
                      // Integer page widths keep month offsets exact on fractional DPRs.
                      child: SizedBox(
                        width: constraints.maxWidth.floorToDouble(),
                        child: TableCalendar<void>(
                          locale: 'pt_BR',
                          firstDay: DateTime(1900),
                          lastDay: DateTime(2200, 12, 31),
                          focusedDay: _focus,
                          currentDay: now,
                          startingDayOfWeek: StartingDayOfWeek.monday,
                          availableGestures: AvailableGestures.horizontalSwipe,
                          rowHeight: 50,
                          daysOfWeekHeight:
                              12 + MediaQuery.textScalerOf(context).scale(13),
                          sixWeekMonthsEnforced: true,
                          availableCalendarFormats: const {
                            CalendarFormat.month: 'Mês',
                          },
                          headerStyle: HeaderStyle(
                            titleCentered: true,
                            formatButtonVisible: false,
                            leftChevronIcon: const Icon(
                              Icons.chevron_left,
                              color: AppTheme.plum,
                            ),
                            rightChevronIcon: const Icon(
                              Icons.chevron_right,
                              color: AppTheme.plum,
                            ),
                            titleTextStyle: type.titleMedium!.copyWith(
                              color: AppTheme.plum,
                            ),
                            titleTextFormatter: (date, locale) =>
                                DateFormat.yMMMM(locale).format(date),
                          ),
                          onPageChanged: (focused) =>
                              setState(() => _focus = civilDate(focused)),
                          onDaySelected: (selected, focused) =>
                              _select(selected, focused, view, now),
                          calendarBuilders: CalendarBuilders<void>(
                            dowBuilder: (context, date) => Center(
                              child: Semantics(
                                label: DateFormat.EEEE('pt_BR').format(date),
                                excludeSemantics: true,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    DateFormat.E('pt_BR')
                                        .format(date)
                                        .replaceFirst('.', ''),
                                    style: type.labelLarge?.copyWith(
                                      color: AppTheme.muted,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            prioritizedBuilder: (context, day, focused) {
                              final date = civilDate(day);
                              final edit = _edits[date];
                              final phase = switch (edit) {
                                true => CyclePhase.period,
                                false => CyclePhase.unknown,
                                null => view.phaseOn(date),
                              };
                              return _DayCell(
                                key: ValueKey(
                                  'calendar-day-${date.toIso8601String()}',
                                ),
                                date: date,
                                phase: phase,
                                selected:
                                    _selected != null &&
                                    sameCivilDay(date, _selected!),
                                today: sameCivilDay(date, now),
                                outsideMonth: date.month != focused.month,
                                faded: _editing && date.isAfter(civilDate(now)),
                                edit: edit,
                                log: view.logOn(date),
                                slowDown: view.suggestsSlowingDown(date),
                                higherEnergy: view.hasHigherEnergyPattern(date),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (showDaySummary)
                  _MonthDaySummary(day: focusedDay, now: now, view: view),
              ],
            ),
          ),
        const SizedBox(height: 15),
        if (_editing) ...[
          Text('Editar menstruação', style: type.titleMedium),
          const SizedBox(height: 5),
          const Text(
            'Toque em dias de hoje ou anteriores para marcar ou desmarcar o fluxo.',
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _saving || _edits.isEmpty ? null : _save,
            icon: const Icon(Icons.check),
            label: Text(
              _saving ? 'Salvando…' : 'Salvar dias (${_edits.length})',
            ),
          ),
        ] else
          FilledButton.icon(
            onPressed: () => startPeriodEdit(_selected ?? _focus),
            icon: const Icon(Icons.water_drop_outlined),
            label: const Text('Editar menstruação'),
          ),
        const SizedBox(height: 16),
        const _CalendarLegend(),
      ],
    );
  }
}

class _MonthDaySummary extends StatelessWidget {
  const _MonthDaySummary({
    required this.day,
    required this.now,
    required this.view,
  });

  final DateTime day;
  final DateTime now;
  final CycleView view;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final cycle = view.cycleOn(day);
    final phase = view.phaseOn(day, cycle);
    final date = DateFormat.MMMMd('pt_BR').format(day);
    final cycleDay = cycle == null
        ? null
        : 'Dia ${civilDaysBetween(cycle.startDate, day) + 1} do ciclo'
              '${view.isProjected(cycle) ? ' projetado' : ''}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppTheme.background,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(Icons.event_outlined, color: phase.color, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sameCivilDay(day, now) ? 'Hoje, $date' : date,
                      style: type.titleMedium,
                    ),
                    Text(
                      [phase.label, ?cycleDay].join(' · '),
                      style: type.bodyMedium,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _YearCalendar extends StatelessWidget {
  const _YearCalendar({
    required this.year,
    required this.view,
    required this.now,
    required this.onYearChanged,
    required this.onMonthSelected,
  });
  final int year;
  final CycleView view;
  final DateTime now;
  final ValueChanged<int> onYearChanged;
  final ValueChanged<int> onMonthSelected;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            tooltip: 'Ano anterior',
            onPressed: year > 1900 ? () => onYearChanged(year - 1) : null,
            icon: const Icon(Icons.chevron_left),
          ),
          Text('$year', style: Theme.of(context).textTheme.titleLarge),
          IconButton(
            tooltip: 'Próximo ano',
            onPressed: year < 2200 ? () => onYearChanged(year + 1) : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
      LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 700
              ? 4
              : constraints.maxWidth >= 330
              ? 3
              : 2;
          return GridView.builder(
            key: const ValueKey('calendar-year-grid'),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 12,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              mainAxisExtent: 164 * MediaQuery.textScalerOf(context).scale(1),
            ),
            itemBuilder: (context, index) => _MonthTile(
              year: year,
              month: index + 1,
              view: view,
              now: now,
              onTap: () => onMonthSelected(index + 1),
            ),
          );
        },
      ),
    ],
  );
}

class _MonthTile extends StatelessWidget {
  const _MonthTile({
    required this.year,
    required this.month,
    required this.view,
    required this.now,
    required this.onTap,
  });
  final int year;
  final int month;
  final CycleView view;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final first = DateTime(year, month);
    final isCurrentMonth = year == now.year && month == now.month;
    final count = DateTime(year, month + 1, 0).day;
    final offset = first.weekday - 1;
    final label = DateFormat.MMMM('pt_BR').format(first);
    final days = List.generate(
      count,
      (index) => DateTime(year, month, index + 1),
    );
    final phases = [for (final date in days) view.phaseOn(date)];
    final slowDays = [for (final date in days) view.suggestsSlowingDown(date)];
    final highDays = [
      for (var i = 0; i < days.length; i++)
        !slowDays[i] && view.hasHigherEnergyPattern(days[i]),
    ];
    final summaries = <String>[];
    final highCount = highDays.where((value) => value).length;
    if (highCount > 0) {
      summaries.add(
        '$highCount dias com disposição recorrente, padrão pessoal',
      );
    }
    final slowCount = slowDays.where((value) => value).length;
    if (slowCount > 0) {
      summaries.add('$slowCount dias de desacelerar, padrão pessoal');
    }
    for (final phase in [
      CyclePhase.period,
      CyclePhase.predictedPeriod,
      CyclePhase.fertile,
      CyclePhase.ovulation,
      CyclePhase.thermal,
    ]) {
      final matches = phases.where((value) => value == phase).length;
      if (matches > 0) summaries.add('$matches dias: ${phase.label}');
    }
    return Semantics(
      button: true,
      label: [
        '$label de $year',
        if (isCurrentMonth) 'Mês atual',
        ...summaries,
        'Abrir mês',
      ].join('. '),
      onTap: onTap,
      excludeSemantics: true,
      child: Card(
        color: isCurrentMonth ? AppTheme.lavender : null,
        child: InkWell(
          key: ValueKey('calendar-month-$month'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.all(7),
            child: Column(
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    for (final weekday in ['S', 'T', 'Q', 'Q', 'S', 'S', 'D'])
                      Expanded(
                        child: Text(
                          weekday,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppTheme.muted,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                for (var week = 0; week < 6; week++)
                  Expanded(
                    child: Row(
                      children: [
                        for (var weekday = 0; weekday < 7; weekday++)
                          Expanded(
                            child: _miniDay(
                              week * 7 + weekday - offset,
                              days,
                              phases,
                              slowDays,
                              highDays,
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _miniDay(
    int index,
    List<DateTime> days,
    List<CyclePhase> phases,
    List<bool> slowDays,
    List<bool> highDays,
  ) {
    if (index < 0 || index >= days.length) return const SizedBox.shrink();
    final date = days[index];
    final phase = phases[index];
    final marked =
        phase == CyclePhase.period ||
        phase == CyclePhase.predictedPeriod ||
        phase == CyclePhase.fertile ||
        phase == CyclePhase.ovulation ||
        phase == CyclePhase.thermal;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${date.day}',
              style: TextStyle(
                fontSize: 10,
                color: AppTheme.ink,
                fontWeight: sameCivilDay(date, now)
                    ? FontWeight.w900
                    : FontWeight.w400,
              ),
            ),
          ),
        ),
        SizedBox(
          height: 5,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (marked)
                Container(
                  width: phase == CyclePhase.ovulation ? 6 : 4,
                  height: 4,
                  decoration: BoxDecoration(
                    color: phase == CyclePhase.predictedPeriod
                        ? Colors.transparent
                        : phase.color,
                    border: phase == CyclePhase.predictedPeriod
                        ? Border.all(color: phase.color)
                        : null,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              if (slowDays[index])
                const Icon(
                  Icons.spa_outlined,
                  size: 5,
                  color: AppTheme.lilacInk,
                )
              else if (highDays[index])
                const Icon(
                  Icons.bolt_outlined,
                  size: 5,
                  color: AppTheme.fertile,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    super.key,
    required this.date,
    required this.phase,
    required this.selected,
    required this.today,
    required this.outsideMonth,
    required this.faded,
    required this.edit,
    required this.log,
    required this.slowDown,
    required this.higherEnergy,
  });

  final DateTime date;
  final CyclePhase phase;
  final bool selected;
  final bool today;
  final bool outsideMonth;
  final bool faded;
  final bool? edit;
  final DailyLogEntity? log;
  final bool slowDown;
  final bool higherEnergy;

  @override
  Widget build(BuildContext context) {
    final markers = [
      if (log?.symptoms.isNotEmpty ?? false) (AppTheme.lilacInk, 'sintomas'),
      if ((log?.intercourse ?? Intercourse.none) != Intercourse.none)
        (AppTheme.rose, 'relação'),
      if ((log?.lhTestResult ?? LhTestResult.notTested) !=
          LhTestResult.notTested)
        (AppTheme.fertile, 'teste de LH'),
    ];
    final dateLabel = DateFormat.yMMMMd('pt_BR').format(date);
    final plainDay =
        phase == CyclePhase.unknown ||
        phase == CyclePhase.follicular ||
        phase == CyclePhase.luteal;
    final textColor = selected && plainDay || phase == CyclePhase.period
        ? Colors.white
        : phase == CyclePhase.unknown || phase == CyclePhase.follicular
        ? AppTheme.ink
        : phase.color;
    final animate = !MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      selected: selected,
      label: [
        dateLabel,
        if (today) 'Hoje',
        if (faded) 'Edição indisponível para dias futuros',
        if (edit == false) 'Menstruação marcada para remoção' else phase.label,
        if (edit == true) 'Marcação pendente de salvar',
        ...markers.map((marker) => marker.$2),
        if (slowDown)
          'Dia de desacelerar, padrão pessoal'
        else if (higherEnergy)
          'Disposição recorrente, padrão pessoal',
      ].join('. '),
      excludeSemantics: true,
      child: Opacity(
        opacity: faded && !selected
            ? .54
            : outsideMonth && !selected
            ? .76
            : 1,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              width: 37,
              height: 37,
              duration: animate
                  ? const Duration(milliseconds: 180)
                  : Duration.zero,
              curve: Curves.easeOutCubic,
              decoration: BoxDecoration(
                color: selected
                    ? plainDay
                          ? AppTheme.plum
                          : AppTheme.lavender
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: selected
                      ? AppTheme.plum
                      : today
                      ? AppTheme.lilacInk
                      : Colors.transparent,
                  width: selected ? 2 : 1,
                ),
              ),
              alignment: Alignment.center,
              child: _PhaseDisc(
                phase: phase,
                size: 31,
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${date.day}',
                      maxLines: 1,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 15,
                        fontWeight:
                            selected || today || phase == CyclePhase.ovulation
                            ? FontWeight.w800
                            : FontWeight.w600,
                        decoration: edit == false
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 2),
            SizedBox(
              height: 9,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (slowDown)
                    const Icon(
                      Icons.spa_outlined,
                      size: 9,
                      color: AppTheme.lilacInk,
                    )
                  else if (higherEnergy)
                    const Icon(
                      Icons.bolt_outlined,
                      size: 9,
                      color: AppTheme.fertile,
                    ),
                  for (final (color, _) in markers)
                    Container(
                      width: 5,
                      height: 5,
                      margin: const EdgeInsets.symmetric(horizontal: 1),
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhaseDisc extends StatelessWidget {
  const _PhaseDisc({required this.phase, required this.size, this.child});

  final CyclePhase phase;
  final double size;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final fill = switch (phase) {
      CyclePhase.period => phase.color,
      CyclePhase.fertile ||
      CyclePhase.ovulation ||
      CyclePhase.thermal ||
      CyclePhase.predictedPeriod => phase.fill,
      _ => Colors.transparent,
    };
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: phase == CyclePhase.predictedPeriod
            ? _DashedCircle(phase.color)
            : null,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: phase == CyclePhase.predictedPeriod
                ? Colors.transparent
                : fill,
            shape: BoxShape.circle,
            border: switch (phase) {
              CyclePhase.ovulation => Border.all(
                color: phase.color,
                width: 1.4,
              ),
              CyclePhase.thermal => Border.all(color: phase.color, width: 2.6),
              _ => null,
            },
          ),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _DashedCircle extends CustomPainter {
  const _DashedCircle(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.shortestSide / 2 - 1,
    );
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var i = 0; i < 12; i++) {
      const step = math.pi / 6;
      canvas.drawArc(rect, i * step, step * .58, false, line);
    }
  }

  @override
  bool shouldRepaint(covariant _DashedCircle oldDelegate) =>
      color != oldDelegate.color;
}

class _CalendarLegend extends StatelessWidget {
  const _CalendarLegend();

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text('Fases e previsões', style: type.titleMedium),
            ),
            const SizedBox(height: 9),
            const Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                _LegendItem(
                  marker: _PhaseDisc(phase: CyclePhase.period, size: 17),
                  label: 'Menstruação',
                ),
                _LegendItem(
                  marker: _PhaseDisc(
                    phase: CyclePhase.predictedPeriod,
                    size: 17,
                  ),
                  label: 'Menstruação prevista',
                ),
                _LegendItem(
                  marker: _PhaseDisc(phase: CyclePhase.fertile, size: 17),
                  label: 'Janela fértil',
                ),
                _LegendItem(
                  marker: _PhaseDisc(phase: CyclePhase.ovulation, size: 17),
                  label: 'Ovulação estimada',
                ),
                _LegendItem(
                  marker: _PhaseDisc(phase: CyclePhase.thermal, size: 17),
                  label: 'Indício térmico',
                ),
              ],
            ),
            const Divider(height: 24, color: AppTheme.border),
            Semantics(
              header: true,
              child: Text(
                'Registros e padrões pessoais',
                style: type.titleMedium,
              ),
            ),
            const SizedBox(height: 9),
            const Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                _LegendItem(
                  marker: Icon(Icons.circle, size: 6, color: AppTheme.lilacInk),
                  label: 'Sintomas',
                ),
                _LegendItem(
                  marker: Icon(Icons.circle, size: 6, color: AppTheme.rose),
                  label: 'Relação',
                ),
                _LegendItem(
                  marker: Icon(Icons.circle, size: 6, color: AppTheme.fertile),
                  label: 'Teste de LH',
                ),
                _LegendItem(
                  marker: Icon(
                    Icons.spa_outlined,
                    size: 15,
                    color: AppTheme.lilacInk,
                  ),
                  label: 'Dia de desacelerar',
                ),
                _LegendItem(
                  marker: Icon(
                    Icons.bolt_outlined,
                    size: 15,
                    color: AppTheme.fertile,
                  ),
                  label: 'Disposição recorrente',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.marker, required this.label});

  final Widget marker;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox(width: 17, child: Center(child: marker)),
      const SizedBox(width: 6),
      Flexible(
        child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
      ),
    ],
  );
}

class _DayDetails extends ConsumerWidget {
  const _DayDetails({required this.day});
  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(cycleDataProvider).asData?.value;
    if (data == null) return const SizedBox.shrink();
    final now = ref.watch(clockProvider).asData?.value ?? DateTime.now();
    final isToday = sameCivilDay(day, now);
    final future = day.isAfter(civilDate(now));
    final view = CycleView(data);
    final cycle = view.cycleOn(day);
    final phase = view.phaseOn(day, cycle);
    final log = view.logOn(day);
    final energy = view.intelligenceOn(day, cycle)?.energy;
    final type = Theme.of(context).textTheme;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: .76,
      minChildSize: .45,
      maxChildSize: .97,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        children: [
          Text(
            DateFormat.yMMMMd('pt_BR').format(day),
            style: type.headlineMedium,
          ),
          if (cycle != null)
            Text(
              'Dia ${civilDaysBetween(cycle.startDate, day) + 1} do ciclo${view.isProjected(cycle) ? ' projetado' : ''}',
              style: type.titleMedium,
            ),
          Text(
            phase.label,
            style: type.bodyMedium?.copyWith(color: phase.color),
          ),
          const SizedBox(height: 13),
          if (cycle != null)
            FertilityTrend(
              reference: view.fertilityAt(
                isToday ? now : DateTime(day.year, day.month, day.day, 12),
                cycle,
              ),
              points: view.fertilityHours(day, cycle),
              isToday: isToday,
              compact: true,
              thermalShift: view.windowClosed(isToday ? now : day, cycle),
            )
          else
            const Text(
              'Sem início de ciclo registrado para estimar a tendência neste dia.',
            ),
          if (energy?.suggestSlowingDown ?? false) ...[
            const SizedBox(height: 14),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.spa_outlined, color: AppTheme.lilacInk),
              title: const Text('Dia de desacelerar'),
              subtitle: Text(energy!.message),
            ),
          ] else if (energy?.hasRecurringHigherEnergy ?? false) ...[
            const SizedBox(height: 14),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.bolt_outlined, color: AppTheme.fertile),
              title: const Text('Disposição recorrente'),
              subtitle: Text(energy!.message),
            ),
          ],
          const SizedBox(height: 17),
          Text('Registros do dia', style: type.titleMedium),
          const SizedBox(height: 6),
          _LogSummary(log: log),
          if (!future) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => DailyLogScreen(date: day),
                ),
              ),
              icon: const Icon(Icons.edit_outlined),
              label: Text(
                log == null ? 'Adicionar registro' : 'Editar registro',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LogSummary extends StatelessWidget {
  const _LogSummary({required this.log});
  final DailyLogEntity? log;

  @override
  Widget build(BuildContext context) {
    final item = log;
    if (item == null) return const Text('Nenhum registro disponível.');
    final flow = switch (item.flowIntensity) {
      FlowIntensity.none => null,
      FlowIntensity.spotting => 'Escape',
      FlowIntensity.light => 'Fluxo leve',
      FlowIntensity.medium => 'Fluxo moderado',
      FlowIntensity.heavy => 'Fluxo intenso',
    };
    final lh = switch (item.lhTestResult) {
      LhTestResult.notTested => null,
      LhTestResult.negative => 'LH negativo',
      LhTestResult.positive => 'LH positivo',
      LhTestResult.peak => 'Pico de LH',
    };
    final mucus = switch (item.cervicalMucus) {
      CervicalMucus.none => null,
      CervicalMucus.dry => 'Muco seco',
      CervicalMucus.sticky => 'Muco pegajoso',
      CervicalMucus.creamy => 'Muco cremoso',
      CervicalMucus.eggWhite => 'Muco clara de ovo',
    };
    final sex = switch (item.intercourse) {
      Intercourse.none => null,
      Intercourse.protected => 'Relação protegida',
      Intercourse.unprotected => 'Relação desprotegida',
    };
    final temperature = item.basalBodyTemp;
    final entries = [
      ?flow,
      ?lh,
      ?mucus,
      ?sex,
      if (temperature != null)
        '${NumberFormat('0.00', 'pt_BR').format(temperature)} °C',
      ...item.symptoms,
      ...item.moods,
    ];
    if (entries.isEmpty && item.notes.trim().isEmpty) {
      return const Text('Nenhum registro disponível.');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 5,
          children: [
            for (final entry in entries)
              Chip(label: Text(entry), visualDensity: VisualDensity.compact),
          ],
        ),
        if (item.notes.trim().isNotEmpty) Text(item.notes),
      ],
    );
  }
}
