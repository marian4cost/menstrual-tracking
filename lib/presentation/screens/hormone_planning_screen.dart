import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/date_utils.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/cycle_intelligence.dart';
import '../providers/cycle_providers.dart';
import '../providers/cycle_view.dart';

/// A date-led planner: illustrative hormones and optional recorded energy patterns.
class HormonePlanningScreen extends ConsumerStatefulWidget {
  const HormonePlanningScreen({super.key, this.initialDate});
  final DateTime? initialDate;

  @override
  ConsumerState<HormonePlanningScreen> createState() =>
      _HormonePlanningScreenState();
}

class _HormonePlanningScreenState extends ConsumerState<HormonePlanningScreen> {
  late DateTime _selected;

  @override
  void initState() {
    super.initState();
    _selected = civilDate(widget.initialDate ?? DateTime.now());
  }

  Future<void> _chooseDate() async {
    final today = civilDate(DateTime.now());
    final first = _selected.isBefore(today) ? _selected : today;
    final last = addCivilDays(today, 365);
    final date = await showDatePicker(
      context: context,
      initialDate: _selected.isAfter(last) ? last : _selected,
      firstDate: first,
      lastDate: last,
      helpText: 'Escolha um dia para planejar',
    );
    if (date != null && mounted) setState(() => _selected = date);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Hormônios e planejamento')),
    body: ref
        .watch(cycleDataProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: TextButton.icon(
              onPressed: () => ref.invalidate(cycleDataProvider),
              icon: const Icon(Icons.refresh),
              label: const Text('Tentar carregar novamente'),
            ),
          ),
          data: (data) {
            final view = CycleView(data);
            final cycle = view.cycleOn(_selected);
            final insight = view.intelligenceOn(_selected, cycle);
            final curve = cycle == null
                ? const <CycleDayInsight>[]
                : view.intelligenceCurve(cycle);
            final signaledDays = curve
                .where(
                  (day) =>
                      day.energy.suggestSlowingDown ||
                      day.energy.hasRecurringHigherEnergy,
                )
                .toList();
            final today = civilDate(DateTime.now());
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              children: [
                Text(
                  'Planeje no seu ritmo',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Explore as fases previstas e escolha tarefas de acordo '
                  'com sua rotina e como você se sente.',
                ),
                const SizedBox(height: 20),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            IconButton(
                              tooltip: 'Dia anterior',
                              onPressed: () => setState(
                                () => _selected = addCivilDays(_selected, -1),
                              ),
                              icon: const Icon(Icons.chevron_left),
                            ),
                            Expanded(
                              child: TextButton.icon(
                                onPressed: _chooseDate,
                                icon: const Icon(Icons.calendar_month_outlined),
                                label: Text(_fullDate(_selected)),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Próximo dia',
                              onPressed: () => setState(
                                () => _selected = addCivilDays(_selected, 1),
                              ),
                              icon: const Icon(Icons.chevron_right),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ActionChip(
                              label: const Text('Hoje'),
                              onPressed: () =>
                                  setState(() => _selected = today),
                            ),
                            ActionChip(
                              label: const Text('Em 7 dias'),
                              onPressed: () => setState(
                                () => _selected = addCivilDays(today, 7),
                              ),
                            ),
                            ActionChip(
                              label: const Text('Em 30 dias'),
                              onPressed: () => setState(
                                () => _selected = addCivilDays(today, 30),
                              ),
                            ),
                          ],
                        ),
                        if (cycle != null) ...[
                          const SizedBox(height: 14),
                          Text(
                            '${view.isProjected(cycle) ? 'Ciclo projetado' : 'Ciclo registrado'} '
                            '· início ${_shortDate(cycle.startDate)}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                if (insight == null || curve.isEmpty)
                  const _PlanningCard(
                    title: 'Vamos começar pelo seu ciclo',
                    child: Text(
                      'Registre o início da menstruação para visualizar '
                      'as fases e as curvas ilustrativas. Não há uma estimativa '
                      'disponível para esta data.',
                    ),
                  )
                else ...[
                  _PlanningCard(
                    title: 'Curvas hormonais ilustrativas',
                    subtitle: 'Escala relativa de 0 a 100 · toque para escolher um dia',
                    child: _HormoneChart(
                      curve: curve,
                      selectedDay: insight.cycleDay,
                      onSelect: (date) =>
                          setState(() => _selected = civilDate(date)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    insight.hormones.explanation,
                    style: const TextStyle(fontSize: 12, height: 1.5),
                  ),
                  const SizedBox(height: 20),
                  _PlanningCard(
                    title:
                        '${_phaseName(insight.phase)} · dia ${insight.cycleDay}',
                    subtitle: 'Uma possibilidade para o seu dia',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(insight.optionalSuggestion),
                        const SizedBox(height: 14),
                        const Text(
                          'As fases não determinam sua capacidade cognitiva '
                          'ou produtividade. Você pode adaptar ou ignorar as sugestões.',
                          style: TextStyle(fontSize: 12, height: 1.5),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _PlanningCard(
                    title: 'Sua energia, pelos seus registros',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (signaledDays.isNotEmpty) ...[
                          const Text(
                            'Sinais pessoais neste ciclo',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 8),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (final day in signaledDays)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ChoiceChip(
                                      selected: sameCivilDay(
                                        day.date,
                                        _selected,
                                      ),
                                      avatar: Icon(
                                        day.energy.suggestSlowingDown
                                            ? Icons.self_improvement_outlined
                                            : Icons.bolt_outlined,
                                        size: 18,
                                      ),
                                      label: Text(
                                        '${_shortDate(day.date)} · '
                                        '${_energySignalLabel(day.energy)}',
                                      ),
                                      onSelected: (_) => setState(
                                        () => _selected = civilDate(day.date),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                        if (insight.energy.suggestSlowingDown ||
                            insight.energy.hasRecurringHigherEnergy) ...[
                          Chip(
                            avatar: Icon(
                              insight.energy.suggestSlowingDown
                                  ? Icons.self_improvement_outlined
                                  : Icons.bolt_outlined,
                              size: 18,
                            ),
                            label: Text(
                              '${_shortDate(insight.date)} · '
                              '${_energySignalLabel(insight.energy)}',
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        Text(insight.energy.message),
                        const SizedBox(height: 10),
                        const Text(
                          'Ausência de registro não é ausência de sintoma. '
                          'A linha de energia aparece apenas nos dias com um padrão '
                          'pessoal sustentado pelo histórico.',
                          style: TextStyle(fontSize: 12, height: 1.5),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                const Text(
                  'Previsões podem mudar com novos registros. Estas curvas '
                  'não são medições hormonais e não orientam contracepção.',
                  style: TextStyle(fontSize: 12, height: 1.5),
                ),
              ],
            );
          },
        ),
  );
}

class _PlanningCard extends StatelessWidget {
  const _PlanningCard({
    required this.title,
    required this.child,
    this.subtitle,
  });
  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(subtitle!, style: const TextStyle(fontSize: 12)),
          ],
          const SizedBox(height: 20),
          child,
        ],
      ),
    ),
  );
}

class _HormoneChart extends StatelessWidget {
  const _HormoneChart({
    required this.curve,
    required this.selectedDay,
    required this.onSelect,
  });
  final List<CycleDayInsight> curve;
  final int selectedDay;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final hasEnergy = curve.any((p) => p.energy.relativeIndex != null);
    final selected = curve[(selectedDay - 1).clamp(0, curve.length - 1)];
    final series =
        <
          ({String label, Color color, double? Function(CycleDayInsight) value})
        >[
          (
            label: 'Estrogênio · E2',
            color: AppTheme.rose,
            value: (p) => p.hormones.estrogen,
          ),
          (
            label: 'Progesterona · P4',
            color: AppTheme.lilacInk,
            value: (p) => p.hormones.progesterone,
          ),
          (label: 'LH', color: AppTheme.fertile, value: (p) => p.hormones.lh),
          if (hasEnergy)
            (
              label: 'Energia pessoal',
              color: const Color(0xFFAA641E),
              value: (p) => p.energy.relativeIndex,
            ),
        ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 14,
          runSpacing: 10,
          children: [
            for (final line in series)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle, color: line.color, size: 9),
                  const SizedBox(width: 6),
                  Text(line.label, style: const TextStyle(fontSize: 11)),
                ],
              ),
          ],
        ),
        const SizedBox(height: 24),
        Semantics(
          label:
              'Curvas ilustrativas em escala relativa de zero a cem. '
              'Selecionado dia ${selected.cycleDay}, ${_shortDate(selected.date)}. '
              'Use o seletor de data acima para explorar cada dia.',
          child: SizedBox(
            height: 240,
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: math.max(1, curve.length - 1).toDouble(),
                minY: 0,
                maxY: 100,
                borderData: FlBorderData(show: false),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: 25,
                  getDrawingHorizontalLine: (_) =>
                      const FlLine(color: AppTheme.border, strokeWidth: 1),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  leftTitles: const AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 25,
                      reservedSize: 34,
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: math
                          .max(1, (curve.length / 5).round())
                          .toDouble(),
                      reservedSize: 32,
                      getTitlesWidget: (x, meta) {
                        final i = x.round();
                        if (i < 0 || i >= curve.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            _shortDate(curve[i].date),
                            style: const TextStyle(fontSize: 10),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                extraLinesData: ExtraLinesData(
                  verticalLines: [
                    VerticalLine(
                      x: (selectedDay - 1).toDouble(),
                      color: AppTheme.muted.withValues(alpha: .45),
                      strokeWidth: 1,
                      dashArray: [4, 4],
                    ),
                  ],
                ),
                lineBarsData: [
                  for (final line in series)
                    LineChartBarData(
                      spots: [
                        for (var i = 0; i < curve.length; i++)
                          line.value(curve[i]) == null
                              ? FlSpot.nullSpot
                              : FlSpot(i.toDouble(), line.value(curve[i])!),
                      ],
                      color: line.color,
                      barWidth: 2.5,
                      isCurved: true,
                      preventCurveOverShooting: true,
                      dotData: FlDotData(show: line.label == 'Energia pessoal'),
                      dashArray: line.label == 'Energia pessoal'
                          ? [5, 4]
                          : null,
                    ),
                ],
                lineTouchData: LineTouchData(
                  touchCallback: (event, response) {
                    if (event is FlTapUpEvent || event is FlPanUpdateEvent) {
                      final spots = response?.lineBarSpots;
                      if (spots == null || spots.isEmpty) return;
                      final i = spots.first.x.round();
                      if (i >= 0 && i < curve.length) onSelect(curve[i].date);
                    }
                  },
                  touchTooltipData: LineTouchTooltipData(
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    getTooltipItems: (spots) => [
                      for (final spot in spots)
                        LineTooltipItem(
                          '${series[spot.barIndex].label}\n'
                          '${spot.y.round()} relativo',
                          const TextStyle(color: Colors.white, fontSize: 12),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          '${_shortDate(selected.date)} · dia ${selected.cycleDay}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        Text(
          'E2 ${selected.hormones.estrogen.round()} · '
          'P4 ${selected.hormones.progesterone.round()} · '
          'LH ${selected.hormones.lh.round()} · valores relativos',
          style: const TextStyle(fontSize: 12),
        ),
      ],
    );
  }
}

String _phaseName(IntelligenceCyclePhase phase) => switch (phase) {
  IntelligenceCyclePhase.menstrual => 'Menstruação',
  IntelligenceCyclePhase.follicular => 'Fase folicular',
  IntelligenceCyclePhase.ovulatory => 'Fase ovulatória',
  IntelligenceCyclePhase.luteal => 'Fase lútea',
};
String _shortDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
String _fullDate(DateTime d) => '${_shortDate(d)}/${d.year}';

String _energySignalLabel(EnergyInsight energy) =>
    energy.suggestSlowingDown && energy.hasRecurringHigherEnergy
    ? 'Pausas e disposição registradas'
    : energy.suggestSlowingDown
    ? 'Considere reservar pausas'
    : 'Disposição recorrente';
