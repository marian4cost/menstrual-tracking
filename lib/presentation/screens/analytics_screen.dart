import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/entities/cycle_intelligence.dart';
import '../providers/cycle_providers.dart';
import '../providers/cycle_view.dart';
import 'hormone_planning_screen.dart';

class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(cycleDataProvider)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Não foi possível carregar suas análises.'),
              TextButton(
                onPressed: () => ref.invalidate(cycleDataProvider),
                child: const Text('Tentar novamente'),
              ),
            ],
          ),
        ),
        data: (data) {
          final cycles = [...data.cycles]
            ..sort((a, b) => a.startDate.compareTo(b.startDate));
          // Only cycles followed by another recorded period are observed lengths.
          final completed = cycles
              .where((cycle) => cycle.endDate != null)
              .toList();
          final recent = completed.reversed.take(6).toList().reversed.toList();
          final lengths = recent.map((c) => c.cycleLength).toList();
          final mean = lengths.isEmpty
              ? 0.0
              : lengths.reduce((a, b) => a + b) / lengths.length;
          final sd = lengths.length < 3
              ? null
              : math.sqrt(
                  lengths
                          .map((n) => math.pow(n - mean, 2))
                          .reduce((a, b) => a + b) /
                      lengths.length,
                );
          final current = cycles.isEmpty ? null : cycles.last;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              Semantics(
                header: true,
                child: Text(
                  'Análises do ciclo',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.tonalIcon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const HormonePlanningScreen(),
                  ),
                ),
                icon: const Icon(Icons.insights_rounded),
                label: const Text('Explorar hormônios e planejamento'),
              ),
              const SizedBox(height: 16),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _metric(
                        context,
                        'Ciclo médio',
                        lengths.isEmpty ? '—' : '${mean.round()} dias',
                        lengths.isEmpty
                            ? 'Aguardando ciclos completos'
                            : '${lengths.length} ciclo(s) observado(s)',
                        AppTheme.lavender,
                        AppTheme.lilacInk,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _metric(
                        context,
                        'Variação',
                        sd == null
                            ? '—'
                            : '±${sd.toStringAsFixed(1).replaceAll('.', ',')} dias',
                        sd == null
                            ? 'Mínimo de 3 ciclos completos'
                            : 'Desvio padrão dos ciclos',
                        AppTheme.follicularSoft,
                        AppTheme.follicular,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              _panel(
                context,
                'Ciclos ao longo do tempo',
                'Últimos 6 ciclos completos · duração e fases estimadas',
                [
                  if (recent.isEmpty)
                    const _EmptyChart(
                      icon: Icons.bar_chart_rounded,
                      text: 'Ao registrar a próxima menstruação, você começa a construir seu histórico.',
                    )
                  else ...[
                    _CycleDurationSummary(cycles: recent),
                    const SizedBox(height: 20),
                    const Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      children: [
                        _Legend('Fase folicular', Color(0xFFD7B3C5)),
                        _Legend('Fase lútea', Color(0xFF8CB9B1)),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _CycleLengthChart(cycles: recent),
                    const SizedBox(height: 8),
                    const Text(
                      'A divisão entre fases depende da estimativa de ovulação e pode mudar com novos registros.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 20),
              _LutealHistory(cycles: recent),
              const SizedBox(height: 20),
              _PhasePatterns(
                view: CycleView(data),
                cycles: recent,
                logs: data.logs,
              ),
              const SizedBox(height: 20),
              _panel(
                context,
                'Temperatura e fertilidade',
                current == null
                    ? 'Seu ciclo atual'
                    : 'Ciclo iniciado em ${_date(current.startDate)}',
                [
                  if (current == null)
                    const _EmptyChart(
                      icon: Icons.show_chart_rounded,
                      text: 'Registre sua menstruação e temperatura basal para acompanhar este gráfico.',
                    )
                  else
                    _CycleTemperatureChart(cycle: current, logs: data.logs),
                ],
              ),
              const SizedBox(height: 20),
              _panel(
                context,
                'Leitura do histórico',
                'Duração e temperatura basal',
                [
                  _insight(
                    Icons.calendar_month_outlined,
                    lengths.length < 3
                        ? 'Seu histórico está começando'
                        : 'Seu intervalo observado',
                    lengths.length < 3
                        ? 'Com 3 ciclos completos, será possível mostrar a variação da duração. Por enquanto, as previsões usam as informações iniciais e os registros disponíveis.'
                        : 'Seus ciclos completos variaram de ${lengths.reduce(math.min)} a ${lengths.reduce(math.max)} dias. Essa faixa descreve seus registros e pode mudar.',
                  ),
                  const SizedBox(height: 18),
                  _insight(
                    Icons.thermostat_outlined,
                    current?.confirmedOvulationDate == null
                        ? 'Temperatura precisa de sequência'
                        : 'Mudança térmica observada',
                    current?.confirmedOvulationDate == null
                        ? 'Uma sequência de medições ao acordar permite observar uma elevação sustentada. Dias sem leitura são preservados como lacunas.'
                        : 'Os registros sugerem uma elevação sustentada após ${_date(current!.confirmedOvulationDate!)}. É um indício retrospectivo de ovulação, sem confirmação clínica.',
                  ),
                  const SizedBox(height: 18),
                  _insight(
                    Icons.edit_note_rounded,
                    '${data.logs.length} dia(s) registrado(s)',
                    'Sono, sintomas e rotina ajudam a interpretar os padrões. Consulte seus registros para lembrar o contexto de cada dia.',
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Text(
                'Estimativas educativas. A janela fértil prevista não é um método contraceptivo e não substitui avaliação profissional.',
                style: TextStyle(fontSize: 12, height: 1.5),
              ),
            ],
          );
        },
      );

  Widget _metric(
    BuildContext context,
    String label,
    String value,
    String note,
    Color background,
    Color foreground,
  ) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: background,
      border: Border.all(color: AppTheme.border),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: foreground,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(value, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(note, style: Theme.of(context).textTheme.bodySmall),
      ],
    ),
  );

  Widget _panel(
    BuildContext context,
    String title,
    String subtitle,
    List<Widget> children,
  ) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: Theme.of(context).textTheme.titleLarge),
          ),
          const SizedBox(height: 5),
          Text(subtitle, style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 20),
          ...children,
        ],
      ),
    ),
  );

  Widget _insight(IconData icon, String title, String text) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, color: const Color(0xFF256D67)),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 5),
            Text(text, style: const TextStyle(fontSize: 13, height: 1.5)),
          ],
        ),
      ),
    ],
  );
}

int _days(DateTime a, DateTime b) => DateTime.utc(
  b.year,
  b.month,
  b.day,
).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
String _date(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

class _CycleDurationSummary extends StatelessWidget {
  const _CycleDurationSummary({required this.cycles});

  final List<CycleEntity> cycles;

  @override
  Widget build(BuildContext context) {
    const labelStyle = TextStyle(
      color: AppTheme.muted,
      fontSize: 12,
      fontWeight: FontWeight.w600,
    );
    final valueStyle = Theme.of(context).textTheme.titleMedium;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      decoration: BoxDecoration(
        color: AppTheme.background,
        border: Border.all(color: AppTheme.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          const Row(
            children: [
              Expanded(child: Text('Início do ciclo', style: labelStyle)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Duração',
                  style: labelStyle,
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final cycle in cycles) ...[
            const Divider(height: 1, color: AppTheme.border),
            Semantics(
              container: true,
              label:
                  'Início em ${_date(cycle.startDate)}/${cycle.startDate.year}, '
                  'duração de ${cycle.cycleLength} dias',
              excludeSemantics: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_date(cycle.startDate)}/${cycle.startDate.year}',
                        style: valueStyle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${cycle.cycleLength} dias',
                        style: valueStyle?.copyWith(color: AppTheme.plum),
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CycleLengthChart extends StatelessWidget {
  const _CycleLengthChart({required this.cycles});

  final List<CycleEntity> cycles;

  @override
  Widget build(BuildContext context) {
    const follicularColor = Color(0xFFD7B3C5);
    const lutealColor = Color(0xFF8CB9B1);
    final phases = [
      for (final cycle in cycles)
        (_days(
                  cycle.startDate,
                  cycle.confirmedOvulationDate ?? cycle.predictedOvulationDate,
                ) +
                1)
            .clamp(1, cycle.cycleLength),
    ];
    final description = [
      for (var i = 0; i < cycles.length; i++)
        '${_date(cycles[i].startDate)}, ${cycles[i].cycleLength} dias. '
            '${phases[i]} folicular e ${cycles[i].cycleLength - phases[i]} lútea.',
    ].join(' ');
    final longest = cycles.map((cycle) => cycle.cycleLength).reduce(math.max);
    final step = (longest / 4).ceil().toDouble();
    return Semantics(
      label: description,
      child: SizedBox(
        height: 172,
        child: BarChart(
          BarChartData(
            maxY: step * 4,
            minY: 0,
            gridData: FlGridData(
              drawVerticalLine: false,
              horizontalInterval: step,
            ),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 30,
                  interval: step,
                  getTitlesWidget: (value, meta) => Text(
                    '${value.toInt()} d',
                    style: const TextStyle(fontSize: 10),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 22,
                  getTitlesWidget: (value, meta) {
                    final index = value.toInt();
                    return Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Text(
                        _date(cycles[index].startDate),
                        style: const TextStyle(fontSize: 10),
                      ),
                    );
                  },
                ),
              ),
            ),
            barGroups: [
              for (var i = 0; i < cycles.length; i++)
                BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(
                      toY: cycles[i].cycleLength.toDouble(),
                      width: 20,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(5),
                      ),
                      rodStackItems: [
                        BarChartRodStackItem(
                          0,
                          phases[i].toDouble(),
                          follicularColor,
                        ),
                        if (phases[i] < cycles[i].cycleLength)
                          BarChartRodStackItem(
                            phases[i].toDouble(),
                            cycles[i].cycleLength.toDouble(),
                            lutealColor,
                          ),
                      ],
                    ),
                  ],
                ),
            ],
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                fitInsideHorizontally: true,
                fitInsideVertically: true,
                getTooltipItem: (group, groupIndex, rod, rodIndex) =>
                    BarTooltipItem(
                      '${cycles[group.x].cycleLength} dias\n'
                      '${phases[group.x]} folicular · ${cycles[group.x].cycleLength - phases[group.x]} lútea',
                      const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CycleTemperatureChart extends StatelessWidget {
  const _CycleTemperatureChart({required this.cycle, required this.logs});
  final CycleEntity cycle;
  final List<DailyLogEntity> logs;

  @override
  Widget build(BuildContext context) {
    final scoped = logs
        .where(
          (l) =>
              _days(cycle.startDate, l.date) >= 0 &&
              (cycle.endDate == null || _days(l.date, cycle.endDate!) > 0) &&
              l.basalBodyTemp != null,
        )
        .toList();
    if (scoped.isEmpty) {
      return const _EmptyChart(
        icon: Icons.thermostat_outlined,
        text: 'Ainda não há temperaturas neste ciclo. Registre a primeira medição ao acordar.',
      );
    }
    final ovulation =
        cycle.confirmedOvulationDate ?? cycle.predictedOvulationDate;
    final fertileEnd = _days(cycle.startDate, ovulation).toDouble() + 1;
    final fertileStart = fertileEnd - 6;
    final latestReading = scoped
        .map((l) => _days(cycle.startDate, l.date))
        .reduce(math.max);
    final maxX = math
        .max(math.max(cycle.cycleLength - 1, latestReading), fertileEnd.ceil())
        .clamp(1, double.infinity)
        .toDouble();
    final byDay = {
      for (final log in scoped)
        _days(cycle.startDate, log.date): log.basalBodyTemp!,
    };
    final values = byDay.values.toList()..sort();
    final spots = List.generate(
      maxX.toInt() + 1,
      (i) =>
          byDay[i] == null ? FlSpot.nullSpot : FlSpot(i.toDouble(), byDay[i]!),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Wrap(
          spacing: 14,
          runSpacing: 8,
          children: [
            _Legend('Temperatura · °C', Color(0xFF256D67)),
            _Legend('Janela fértil estimada', Color(0xFFE9E0F3)),
          ],
        ),
        const SizedBox(height: 24),
        SizedBox(
          height: 210,
          child: LineChart(
            LineChartData(
              minX: 0,
              maxX: maxX,
              minY: values.first - .2,
              maxY: values.last + .2,
              borderData: FlBorderData(show: false),
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: .2,
                getDrawingHorizontalLine: (_) =>
                    const FlLine(color: Color(0xFFECE6E2), strokeWidth: 1),
              ),
              rangeAnnotations: RangeAnnotations(
                verticalRangeAnnotations: [
                  VerticalRangeAnnotation(
                    x1: fertileStart.clamp(0, maxX),
                    x2: fertileEnd.clamp(0, maxX),
                    color: const Color(0xFFE9E0F3).withValues(alpha: .7),
                  ),
                ],
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: spots,
                  color: const Color(0xFF256D67),
                  barWidth: 2,
                  dotData: const FlDotData(show: true),
                ),
              ],
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: const AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: .2,
                    reservedSize: 40,
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 30,
                    interval: math.max(1, (maxX / 5).round()).toDouble(),
                    getTitlesWidget: (v, meta) => Padding(
                      padding: const EdgeInsets.only(top: 7),
                      child: Text(
                        _date(
                          DateTime(
                            cycle.startDate.year,
                            cycle.startDate.month,
                            cycle.startDate.day + v.toInt(),
                          ),
                        ),
                        style: const TextStyle(fontSize: 10),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Ovulação: ${_date(ovulation)} · ${cycle.confirmedOvulationDate == null ? 'estimativa' : 'indício térmico'}',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 7),
        const Text(
          'Faixa: 5 dias antes a 1 dia após a ovulação estimada. Pontos são medições; lacunas indicam dias sem dados.',
          style: TextStyle(fontSize: 11, height: 1.5),
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend(this.text, this.color);
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Flexible(child: Text(text, style: const TextStyle(fontSize: 11))),
    ],
  );
}

class _EmptyChart extends StatelessWidget {
  const _EmptyChart({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 18),
    child: Center(
      child: Column(
        children: [
          Icon(icon, size: 36, color: const Color(0xFFA33B62)),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, height: 1.5),
          ),
        ],
      ),
    ),
  );
}

class _LutealHistory extends StatelessWidget {
  const _LutealHistory({required this.cycles});
  final List<CycleEntity> cycles;

  @override
  Widget build(BuildContext context) {
    // Calendar-only estimates are not treated as luteal measurements.
    final observed = <({CycleEntity cycle, int days})>[
      for (final cycle in cycles)
        if (cycle.endDate != null &&
            (cycle.confirmedOvulationDate != null || cycle.lhBasedOvulation))
          (
            cycle: cycle,
            days:
                _days(
                  cycle.confirmedOvulationDate ?? cycle.predictedOvulationDate,
                  cycle.endDate!,
                ) -
                1,
          ),
    ].where((item) => item.days > 0).toList();
    final shortest = observed.isEmpty
        ? null
        : observed.map((item) => item.days).reduce(math.min);
    final longest = observed.isEmpty
        ? null
        : observed.map((item) => item.days).reduce(math.max);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Variação da fase lútea',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            const Text(
              'Últimos 6 ciclos completos · com indício de LH ou temperatura',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 18),
            if (observed.isEmpty)
              const Text(
                'Ainda não há ciclos completos com indício de ovulação '
                'para comparar. A fase lútea de calendário é uma estimativa, '
                'não uma observação.',
              )
            else ...[
              Text(
                shortest == longest
                    ? '$shortest dias'
                    : '$shortest a $longest dias',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 6),
              Text(
                '${observed.length} ciclo(s) com indício registrado',
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 12),
              for (final item in observed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Início ${_date(item.cycle.startDate)} · '
                          '${item.cycle.confirmedOvulationDate != null ? 'BBT' : 'LH'}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      Text(
                        '${item.days} dias',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: 12),
            const Text(
              'LH sugere o momento; temperatura oferece um indício '
              'retrospectivo. Não há confirmação clínica. Ciclos sem indício '
              'não entram na comparação.',
              style: TextStyle(fontSize: 11, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhasePatterns extends StatelessWidget {
  const _PhasePatterns({
    required this.view,
    required this.cycles,
    required this.logs,
  });
  final CycleView view;
  final List<CycleEntity> cycles;
  final List<DailyLogEntity> logs;

  @override
  Widget build(BuildContext context) {
    final days = <IntelligenceCyclePhase, Set<String>>{};
    final signals = <IntelligenceCyclePhase, Map<String, Set<String>>>{};
    for (final log in logs) {
      final cycle = cycles
          .where(
            (c) =>
                _days(c.startDate, log.date) >= 0 &&
                c.endDate != null &&
                _days(log.date, c.endDate!) > 0,
          )
          .firstOrNull;
      if (cycle == null) continue;
      final insight = view.intelligenceOn(log.date, cycle);
      if (insight == null) continue;
      final labels = _recordedSignals(log);
      // Empty symptom/mood fields provide no evidence of a symptom-free day.
      if (labels.isEmpty) continue;
      final key = '${log.date.year}-${log.date.month}-${log.date.day}';
      (days[insight.phase] ??= <String>{}).add(key);
      final phase = signals[insight.phase] ??= <String, Set<String>>{};
      for (final label in labels) {
        (phase[label] ??= <String>{}).add(key);
      }
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Seus registros por fase',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            const Text(
              'Sintomas e humor · últimos 6 ciclos completos',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 18),
            if (signals.isEmpty)
              const Text(
                'Registre sintomas ou humor para começar a reconhecer '
                'padrões no seu histórico.',
              )
            else
              for (final phase in IntelligenceCyclePhase.values)
                if (signals[phase]?.isNotEmpty == true) ...[
                  Text(
                    _intelligencePhaseName(phase),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${days[phase]!.length} dia(s) com sintomas ou humor registrados',
                    style: const TextStyle(fontSize: 11),
                  ),
                  const SizedBox(height: 9),
                  _PatternLabels(signals: signals[phase]!),
                  const SizedBox(height: 18),
                ],
            const Text(
              'Contagens descrevem dias com registro, sem inferir '
              'ausência de sintomas nos outros dias. A classificação das fases '
              'é estimada e pode mudar com novos dados.',
              style: TextStyle(fontSize: 11, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _PatternLabels extends StatelessWidget {
  const _PatternLabels({required this.signals});
  final Map<String, Set<String>> signals;

  @override
  Widget build(BuildContext context) {
    final sorted = signals.entries.toList()
      ..sort((a, b) {
        final count = b.value.length.compareTo(a.value.length);
        return count == 0 ? a.key.compareTo(b.key) : count;
      });
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final item in sorted.take(3))
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              color: AppTheme.lavender.withValues(alpha: .6),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '${item.key} · ${item.value.length} d',
              style: const TextStyle(fontSize: 12, color: AppTheme.lilacInk),
            ),
          ),
      ],
    );
  }
}

Set<String> _recordedSignals(DailyLogEntity log) {
  final aliases = <String, String>{};
  for (final group in dailyLogCatalog.where(
    (g) => g.id == 'moods' || g.id == 'symptoms',
  )) {
    for (final option in group.options) {
      aliases[_normalize(option.id)] = option.label;
      aliases[_normalize(option.label)] = option.label;
    }
  }
  aliases['colica'] = 'Cólicas';
  aliases['fadigas'] = 'Fadiga';
  final raw = <String>{...log.symptoms, ...log.moods};
  for (final group in const ['symptoms', 'moods']) {
    raw.addAll(log.details?.selections[group] ?? const <String>[]);
  }
  final normalized = <String, String>{};
  for (final label in raw) {
    if (label.trim().isEmpty) continue;
    final canonical = aliases[_normalize(label)] ?? label.trim();
    normalized[_normalize(canonical)] = canonical;
  }
  return normalized.values.toSet();
}

String _normalize(String value) {
  var text = value.toLowerCase().trim();
  const accents = {
    'á': 'a',
    'à': 'a',
    'â': 'a',
    'ã': 'a',
    'é': 'e',
    'ê': 'e',
    'í': 'i',
    'ó': 'o',
    'ô': 'o',
    'õ': 'o',
    'ú': 'u',
    'ç': 'c',
  };
  accents.forEach((a, b) => text = text.replaceAll(a, b));
  return text.replaceAll(RegExp(r'\s+'), ' ');
}

String _intelligencePhaseName(IntelligenceCyclePhase phase) => switch (phase) {
  IntelligenceCyclePhase.menstrual => 'Menstruação',
  IntelligenceCyclePhase.follicular => 'Fase folicular',
  IntelligenceCyclePhase.ovulatory => 'Fase ovulatória',
  IntelligenceCyclePhase.luteal => 'Fase lútea',
};
