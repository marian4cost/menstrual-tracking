import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/cycle_providers.dart';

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
          final completed = cycles.length < 2
              ? <CycleEntity>[]
              : cycles.sublist(0, cycles.length - 1);
          final recent = completed.reversed.take(6).toList().reversed.toList();
          final lengths = completed.map((c) => c.cycleLength).toList();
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
              Text(
                'Análises do ciclo',
                style: Theme.of(context).textTheme.headlineLarge,
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: _metric(
                      context,
                      'Ciclo médio',
                      lengths.isEmpty ? '—' : '${mean.round()} dias',
                      lengths.isEmpty
                          ? 'Aguardando ciclos completos'
                          : '${lengths.length} ciclo(s) observado(s)',
                      const Color(0xFFE9E0F3),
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
                      const Color(0xFFE0EEEA),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _panel(
                context,
                'Ciclos ao longo do tempo',
                'Duração e fases estimadas',
                [
                  if (recent.isEmpty)
                    const _EmptyChart(
                      icon: Icons.bar_chart_rounded,
                      text: 'Ao registrar a próxima menstruação, você começa a construir seu histórico.',
                    )
                  else ...[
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
    Color color,
  ) => Container(
    padding: const EdgeInsets.all(16),
    constraints: const BoxConstraints(minHeight: 150),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(24),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12)),
        const SizedBox(height: 12),
        Text(value, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(note, style: const TextStyle(fontSize: 11)),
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
          Text(title, style: Theme.of(context).textTheme.titleLarge),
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
