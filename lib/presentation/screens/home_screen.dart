import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/date_utils.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/cycle_intelligence.dart';
import '../providers/cycle_providers.dart';
import '../providers/cycle_view.dart';
import '../widgets/fertility_trend.dart';
import '../widgets/phase_colors.dart';
import 'daily_log_screen.dart';
import 'hormone_planning_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key, this.onEditPeriod});

  final ValueChanged<DateTime>? onEditPeriod;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  DateTime? _selected;

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(cycleDataProvider).asData?.value;
    if (data == null) return const SizedBox.shrink();
    final now = ref.watch(clockProvider).asData?.value ?? DateTime.now();
    final day = civilDate(_selected ?? now);
    final view = CycleView(data);
    final isToday = sameCivilDay(now, day);
    final isFuture = day.isAfter(civilDate(now));
    final cycle = view.cycleOn(day);
    final phase = view.phaseOn(day, cycle);
    final insight = view.intelligenceOn(day, cycle);
    final dayNumber = cycle == null
        ? null
        : civilDaysBetween(cycle.startDate, day) + 1;
    final type = Theme.of(context).textTheme;

    return ListView(
      key: const PageStorageKey('lume-home'),
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                DateFormat("EEE, d 'de' MMMM", 'pt_BR').format(day),
                style: type.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            if (!isToday)
              TextButton(
                onPressed: () => setState(() => _selected = null),
                child: const Text('Ir para hoje'),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          isToday ? 'Seu ciclo hoje' : 'Seu ciclo neste dia',
          style: type.headlineMedium,
        ),
        const SizedBox(height: 15),
        _WeekStrip(
          day: day,
          now: now,
          view: view,
          onSelect: (date) {
            HapticFeedback.selectionClick();
            setState(() => _selected = date);
          },
        ),
        const SizedBox(height: 16),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: AppTheme.heroGradient,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: AppTheme.border),
            boxShadow: const [AppTheme.softShadow],
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 17, 12, 17),
            child: Column(
              children: [
                _CycleDial(
                  phase: phase,
                  day: dayNumber,
                  length: cycle?.cycleLength ?? 28,
                  onTap: () => _showCycle(context, cycle, view, day),
                ),
                const SizedBox(height: 8),
                Text(
                  _countdown(day, cycle),
                  style: type.titleMedium,
                  textAlign: TextAlign.center,
                ),
                if (cycle != null && view.isProjected(cycle))
                  Text(
                    'Ciclo projetado',
                    style: type.bodySmall?.copyWith(color: AppTheme.muted),
                  ),
                const SizedBox(height: 14),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 9,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: isFuture
                          ? null
                          : widget.onEditPeriod == null
                          ? () => _openLog(context, day)
                          : () => widget.onEditPeriod!(day),
                      icon: const Icon(Icons.water_drop_outlined, size: 17),
                      label: Text(
                        view.isMenstrual(day)
                            ? 'Editar menstruação'
                            : 'Registrar menstruação',
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: isFuture ? null : () => _openLog(context, day),
                      icon: const Icon(Icons.add, size: 17),
                      label: const Text('Registro diário'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (cycle != null)
          FertilityTrend(
            reference: view.fertilityAt(
              isToday ? now : DateTime(day.year, day.month, day.day, 12),
              cycle,
            ),
            points: view.fertilityHours(day, cycle),
            isToday: isToday,
            thermalShift: view.windowClosed(isToday ? now : day, cycle),
          )
        else
          const Card(
            child: Padding(
              padding: EdgeInsets.all(18),
              child: Text(
                'Registre um início de menstruação para calcular a tendência neste dia.',
              ),
            ),
          ),
        if (insight != null) ...[
          const SizedBox(height: 16),
          _DayPlanningCard(insight: insight, phase: phase),
        ],
        const SizedBox(height: 21),
        Text('Insights diários', style: type.titleLarge),
        const SizedBox(height: 11),
        _Insights(phase: phase, goal: data.profile?.goal),
      ],
    );
  }

  static void _openLog(BuildContext context, DateTime day) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => DailyLogScreen(date: day)));
  }

  static String _countdown(DateTime day, CycleEntity? cycle) {
    if (cycle == null) return 'Registre seu ciclo para começar';
    final ovulation = civilDaysBetween(day, CycleView.moment(cycle));
    if (ovulation == 0) {
      return cycle.confirmedOvulationDate == null
          ? 'Ovulação estimada para este dia'
          : 'Padrão térmico registrado';
    }
    if (ovulation > 0) {
      return ovulation == 1
          ? 'Ovulação estimada em 1 dia'
          : 'Ovulação estimada em $ovulation dias';
    }
    final next = CycleView.nextPeriod(cycle);
    final remaining = civilDaysBetween(day, next);
    return switch (remaining) {
      1 => 'Menstruação em 1 dia',
      _ => 'Menstruação em $remaining dias',
    };
  }

  static void _showCycle(
    BuildContext context,
    CycleEntity? cycle,
    CycleView view,
    DateTime date,
  ) {
    if (cycle == null) return;
    final format = DateFormat("d 'de' MMMM", 'pt_BR');
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Fases do ciclo',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.water_drop_outlined,
                  color: CyclePhase.period.color,
                ),
                title: Text(
                  view.isProjected(cycle)
                      ? 'Início previsto'
                      : 'Início registrado',
                ),
                subtitle: Text(format.format(cycle.startDate)),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.blur_circular,
                  color: AppTheme.fertile,
                ),
                title: Text(
                  cycle.confirmedOvulationDate == null
                      ? 'Ovulação estimada'
                      : 'Ovulação sugerida pela BBT',
                ),
                subtitle: Text(format.format(CycleView.moment(cycle))),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.bubble_chart_outlined,
                  color: AppTheme.lilacInk,
                ),
                title: Text(view.phaseOn(date, cycle).label),
                subtitle: Text(
                  'Duração ${cycle.endDate == null ? 'estimada' : 'registrada'} de ${cycle.cycleLength} dias',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeekStrip extends StatelessWidget {
  const _WeekStrip({
    required this.day,
    required this.now,
    required this.view,
    required this.onSelect,
  });

  final DateTime day;
  final DateTime now;
  final CycleView view;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final start = addCivilDays(day, 1 - day.weekday);
    return Row(
      children: [
        IconButton(
          tooltip: 'Semana anterior',
          color: AppTheme.plum,
          visualDensity: VisualDensity.compact,
          onPressed: () => onSelect(addCivilDays(day, -7)),
          icon: const Icon(Icons.chevron_left),
        ),
        for (var i = 0; i < 7; i++)
          Expanded(
            child: _WeekDay(
              date: addCivilDays(start, i),
              day: day,
              now: now,
              view: view,
              onSelect: onSelect,
            ),
          ),
        IconButton(
          tooltip: 'Próxima semana',
          color: AppTheme.plum,
          visualDensity: VisualDensity.compact,
          onPressed: () => onSelect(addCivilDays(day, 7)),
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }
}

class _WeekDay extends StatelessWidget {
  const _WeekDay({
    required this.date,
    required this.day,
    required this.now,
    required this.view,
    required this.onSelect,
  });

  final DateTime date;
  final DateTime day;
  final DateTime now;
  final CycleView view;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final selected = sameCivilDay(date, day);
    final phase = view.phaseOn(date);
    final today = sameCivilDay(date, now);
    final type = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      selected: selected,
      label: '${DateFormat.yMMMMd('pt_BR').format(date)}. ${phase.label}',
      excludeSemantics: true,
      child: InkWell(
        onTap: () => onSelect(date),
        borderRadius: BorderRadius.circular(30),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 1),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? AppTheme.plum : Colors.white,
            border: Border.all(color: today ? AppTheme.plum : AppTheme.border),
            borderRadius: BorderRadius.circular(30),
          ),
          child: Column(
            children: [
              Text(
                const ['S', 'T', 'Q', 'Q', 'S', 'S', 'D'][date.weekday - 1],
                style: type.labelSmall?.copyWith(
                  color: selected ? Colors.white : AppTheme.muted,
                ),
              ),
              Text(
                '${date.day}',
                style: type.labelLarge?.copyWith(
                  color: selected ? Colors.white : AppTheme.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  color: selected ? phase.fill : phase.color,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CycleDial extends StatelessWidget {
  const _CycleDial({
    required this.phase,
    required this.day,
    required this.length,
    required this.onTap,
  });

  final CyclePhase phase;
  final int? day;
  final int length;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final progress = day == null ? 0.0 : (day! / length).clamp(0.0, 1.0);
    return Semantics(
      button: day != null,
      child: InkWell(
        onTap: day == null ? null : onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 208,
          height: 208,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: progress),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 330),
            curve: Curves.easeOutCubic,
            builder: (context, value, child) => CustomPaint(
              painter: _CycleRing(progress: value, color: phase.accent),
              child: child,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'DIA DO CICLO',
                      style: text.labelSmall?.copyWith(
                        letterSpacing: 1.4,
                        color: AppTheme.muted,
                      ),
                    ),
                    Text(
                      day?.toString() ?? '–',
                      style: text.displaySmall?.copyWith(
                        fontSize: 59,
                        color: AppTheme.plum,
                      ),
                    ),
                    SizedBox(
                      width: 128,
                      child: Text(
                        phase.label,
                        textAlign: TextAlign.center,
                        style: text.labelLarge?.copyWith(
                          color: phase.color,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (day != null)
                      const Icon(
                        Icons.expand_more,
                        size: 18,
                        color: AppTheme.muted,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CycleRing extends CustomPainter {
  const _CycleRing({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 12;
    final ring = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius - 7,
      Paint()..color = const Color(0xABFFFFFF),
    );
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    for (var segment = 0; segment < 28; segment++) {
      final slice = 2 * math.pi / 28;
      canvas.drawArc(
        ring,
        -math.pi / 2 + segment * slice,
        slice * .42,
        false,
        track..color = color.withValues(alpha: .20),
      );
    }
    if (progress > 0) {
      canvas.drawArc(
        ring,
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        track..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CycleRing oldDelegate) =>
      progress != oldDelegate.progress || color != oldDelegate.color;
}

class _DayPlanningCard extends StatelessWidget {
  const _DayPlanningCard({required this.insight, required this.phase});

  final CycleDayInsight insight;
  final CyclePhase phase;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final energy = insight.energy;
    return Card(
      color: phase.fill,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(17, 17, 17, 11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  energy.suggestSlowingDown
                      ? Icons.spa_outlined
                      : energy.hasRecurringHigherEnergy
                      ? Icons.bolt_outlined
                      : Icons.wb_twilight,
                  color: phase.color,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'Energia e tarefas do dia',
                    style: type.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            Text(
              energy.suggestSlowingDown || energy.hasRecurringHigherEnergy
                  ? energy.message
                  : insight.optionalSuggestion,
              style: type.bodyMedium,
            ),
            if (!energy.hasSufficientObservations) ...[
              const SizedBox(height: 6),
              Text(
                'A leitura pessoal aparece com mais registros.',
                style: type.bodySmall,
              ),
            ],
            TextButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      HormonePlanningScreen(initialDate: insight.date),
                ),
              ),
              icon: const Icon(Icons.stacked_line_chart),
              label: const Text('Curvas hormonais e planejamento'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Insights extends StatelessWidget {
  const _Insights({required this.phase, required this.goal});

  final CyclePhase phase;
  final CycleGoal? goal;

  @override
  Widget build(BuildContext context) {
    final phaseInsight = switch (phase) {
      CyclePhase.period || CyclePhase.predictedPeriod => (
        'Ritmo do sangramento',
        'O primeiro dia de fluxo é a referência para contar um novo ciclo.',
      ),
      CyclePhase.follicular => (
        'Fase folicular',
        'O intervalo até a ovulação pode variar entre ciclos da mesma pessoa.',
      ),
      CyclePhase.fertile || CyclePhase.ovulation || CyclePhase.thermal => (
        'Sinais de ovulação',
        'Muco, teste de LH e temperatura oferecem pistas em momentos diferentes do ciclo.',
      ),
      CyclePhase.luteal => (
        'Depois da ovulação',
        'A progesterona pode acompanhar uma pequena elevação da temperatura basal.',
      ),
      CyclePhase.unknown => (
        'Seu primeiro registro',
        'Adicionar datas e sintomas ajuda a visualizar padrões ao longo do tempo.',
      ),
    };
    final goalInsight = switch (goal) {
      CycleGoal.conceive => (
        'Acompanhe seus sinais',
        'O horário do teste de LH ajuda o modelo a situar a estimativa.',
      ),
      CycleGoal.avoidPregnancy => (
        'Sobre seu objetivo',
        'As faixas deste diário têm uso educativo e não orientam decisões contraceptivas.',
      ),
      _ => (
        'Observe padrões',
        'Registre humor e sintomas para comparar dias semelhantes ao longo dos ciclos.',
      ),
    };
    final cards = [
      (phaseInsight, Icons.bubble_chart_outlined, phase.fill),
      (goalInsight, Icons.edit_note, AppTheme.lavender),
      (
        (
          'Temperatura basal',
          'O gráfico mostra como as medições variam de um dia para outro.',
        ),
        Icons.thermostat,
        AppTheme.fertileSoft,
      ),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final ((title, body), icon, color) in cards)
            Container(
              width: 212,
              margin: const EdgeInsets.only(right: 10),
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, size: 22, color: AppTheme.plum),
                  const SizedBox(height: 8),
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 5),
                  Text(body),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
