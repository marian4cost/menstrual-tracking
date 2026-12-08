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
  bool _saving = false;
  final _edits = <DateTime, bool>{};

  void startPeriodEdit(DateTime date) {
    setState(() {
      _focus = civilDate(date);
      _selected = _focus;
      if (!_editing) _edits.clear();
      _editing = true;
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
    final type = Theme.of(context).textTheme;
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
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(7, 5, 7, 12),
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
                    rowHeight: 47,
                    daysOfWeekHeight: 28,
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
                      titleTextStyle: type.titleMedium!,
                      titleTextFormatter: (date, locale) =>
                          DateFormat.yMMMM(locale).format(date),
                    ),
                    onPageChanged: (focused) =>
                        setState(() => _focus = civilDate(focused)),
                    onDaySelected: (selected, focused) =>
                        _select(selected, focused, view, now),
                    calendarBuilders: CalendarBuilders<void>(
                      prioritizedBuilder: (context, day, focused) {
                        final date = civilDate(day);
                        final edit = _edits[date];
                        final original = view.phaseOn(date);
                        final phase = switch (edit) {
                          true => CyclePhase.period,
                          false => CyclePhase.unknown,
                          null => original,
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
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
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
        Wrap(
          spacing: 13,
          runSpacing: 8,
          children: [
            _Legend(phase: CyclePhase.period, label: 'Menstruação'),
            _Legend(phase: CyclePhase.predictedPeriod, label: 'Prevista'),
            _Legend(phase: CyclePhase.fertile, label: 'Janela fértil'),
            _Legend(phase: CyclePhase.ovulation, label: 'Ovulação estimada'),
            _Legend(phase: CyclePhase.thermal, label: 'Indício térmico'),
          ],
        ),
        const SizedBox(height: 11),
        const Wrap(
          spacing: 13,
          runSpacing: 6,
          children: [
            _MarkerLegend(color: AppTheme.lilacInk, label: 'Sintomas'),
            _MarkerLegend(color: AppTheme.rose, label: 'Relação'),
            _MarkerLegend(color: AppTheme.fertile, label: 'Teste de LH'),
          ],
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
  });

  final DateTime date;
  final CyclePhase phase;
  final bool selected;
  final bool today;
  final bool outsideMonth;
  final bool faded;
  final bool? edit;
  final DailyLogEntity? log;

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
    final detail = markers.map((marker) => marker.$2).join(', ');
    final dateLabel = DateFormat.yMMMMd('pt_BR').format(date);
    final textColor = switch (phase) {
      CyclePhase.period => Colors.white,
      CyclePhase.unknown || CyclePhase.follicular => AppTheme.ink,
      _ => phase.color,
    };
    return Semantics(
      button: true,
      selected: selected,
      label: '$dateLabel. ${phase.label}${detail.isEmpty ? '' : '. $detail'}',
      excludeSemantics: true,
      child: Opacity(
        opacity: faded
            ? .42
            : outsideMonth
            ? .55
            : 1,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox.square(
              dimension: 33,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: selected || today
                      ? Border.all(
                          color: AppTheme.plum,
                          width: selected ? 1.8 : 1,
                        )
                      : null,
                ),
                child: Center(
                  child: _PhaseDisc(
                    phase: phase,
                    size: selected || today ? 27 : 30,
                    child: Text(
                      '${date.day}',
                      maxLines: 1,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 13,
                        fontWeight: selected || phase == CyclePhase.ovulation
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
              height: 5,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (color, _) in markers)
                    Container(
                      width: 4,
                      height: 4,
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

class _Legend extends StatelessWidget {
  const _Legend({required this.phase, required this.label});
  final CyclePhase phase;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _PhaseDisc(phase: phase, size: 15),
      const SizedBox(width: 5),
      Text(label, style: Theme.of(context).textTheme.labelSmall),
    ],
  );
}

class _MarkerLegend extends StatelessWidget {
  const _MarkerLegend({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(Icons.circle, size: 5, color: color),
      const SizedBox(width: 4),
      Text(label, style: Theme.of(context).textTheme.labelSmall),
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
              reference: view.point(
                isToday ? now : DateTime(day.year, day.month, day.day, 12),
                cycle,
              ),
              points: view.hours(day, cycle),
              isToday: isToday,
              compact: true,
              thermalShift: view.windowClosed(isToday ? now : day, cycle),
            )
          else
            const Text(
              'Sem início de ciclo registrado para estimar a tendência neste dia.',
            ),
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
