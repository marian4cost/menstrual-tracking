import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/entities/cycle_intelligence.dart';

String _fertilityValue(EducationalFertilityIndex point) =>
    '${NumberFormat('0', 'pt_BR').format(point.value)} / 100';

String _fertilityBand(EducationalFertilityIndex point) {
  if (!point.isWithinReferenceWindow) return 'Fora da janela do modelo';
  final hours = point.hoursFromOvulation;
  if (hours > 0) return 'Após a ovulação estimada';
  if (hours >= -24) return 'Pico do modelo';
  if (hours >= -72) return 'Faixa alta do modelo';
  return 'Faixa moderada do modelo';
}

String _fertilityExplanation(EducationalFertilityIndex point) {
  final hours = point.hoursFromOvulation;
  if (hours < -120) {
    return 'Antes da janela estimada de sobrevivência dos espermatozoides.';
  }
  if (hours < -24) {
    return 'Perto da ovulação estimada, o muco fértil pode favorecer a sobrevivência dos espermatozoides.';
  }
  if (hours <= 0) {
    return 'O modelo atinge seu pico nas horas que antecedem a liberação estimada do óvulo.';
  }
  if (hours <= 24) {
    return 'Após a ovulação estimada, a viabilidade do óvulo diminui.';
  }
  return 'Depois da janela estimada de viabilidade do óvulo.';
}

class FertilityTrend extends StatefulWidget {
  const FertilityTrend({
    super.key,
    required this.reference,
    required this.points,
    required this.isToday,
    this.compact = false,
    this.thermalShift = false,
  });

  final EducationalFertilityIndex reference;
  final List<EducationalFertilityIndex> points;
  final bool isToday;
  final bool compact;
  final bool thermalShift;

  @override
  State<FertilityTrend> createState() => _FertilityTrendState();
}

class _FertilityTrendState extends State<FertilityTrend> {
  int? _selected;

  @override
  void didUpdateWidget(covariant FertilityTrend oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reference.dateTime.day != widget.reference.dateTime.day ||
        oldWidget.reference.dateTime.month != widget.reference.dateTime.month ||
        oldWidget.reference.dateTime.year != widget.reference.dateTime.year) {
      _selected = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final points = widget.points;
    final selected = _selected != null && _selected! < points.length
        ? _selected
        : null;
    final point = selected == null ? widget.reference : points[selected];
    final hour = DateFormat('HH:mm', 'pt_BR').format(point.dateTime);
    final accent = !point.isWithinReferenceWindow
        ? AppTheme.lilacInk
        : point.hoursFromOvulation >= -24 && point.hoursFromOvulation <= 0
        ? AppTheme.rose
        : AppTheme.fertile;
    return Card(
      child: Padding(
        padding: EdgeInsets.all(widget.compact ? 15 : 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Tendência de concepção', style: type.titleMedium),
            const SizedBox(height: 5),
            Text(
              '${widget.isToday && selected == null ? 'Agora • ' : ''}$hour · índice educativo',
              style: type.bodySmall?.copyWith(color: AppTheme.muted),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  _fertilityValue(point),
                  style: type.displaySmall?.copyWith(color: accent),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 7,
                      horizontal: 10,
                    ),
                    child: Text(
                      _fertilityBand(point),
                      style: type.labelMedium?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Semantics(
              label: 'Curva horária. Use o seletor de hora abaixo para consultar os valores.',
              child: SizedBox(
                height: widget.compact ? 103 : 143,
                child: LineChart(
                  LineChartData(
                    minX: 0,
                    maxX: 23,
                    minY: 0,
                    maxY: 100,
                    clipData: const FlClipData.all(),
                    borderData: FlBorderData(show: false),
                    gridData: const FlGridData(
                      drawVerticalLine: false,
                      horizontalInterval: 25,
                    ),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(),
                      rightTitles: const AxisTitles(),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: !widget.compact,
                          reservedSize: 33,
                          interval: 25,
                          getTitlesWidget: (value, meta) =>
                              Text('${value.toInt()}', style: type.labelSmall),
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          interval: 1,
                          reservedSize: 23,
                          getTitlesWidget: (value, meta) {
                            if (![0, 6, 12, 18, 23].contains(value)) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                '${value.toInt().toString().padLeft(2, '0')}h',
                                style: type.labelSmall,
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    lineTouchData: LineTouchData(
                      handleBuiltInTouches: false,
                      touchCallback: (event, response) {
                        final nearest = response?.lineBarSpots?.firstOrNull;
                        if (event.isInterestedForInteractions &&
                            nearest != null) {
                          setState(() => _selected = nearest.spotIndex);
                        }
                      },
                    ),
                    extraLinesData: ExtraLinesData(
                      verticalLines: [
                        VerticalLine(
                          x: point.dateTime.hour.toDouble(),
                          color: accent.withValues(alpha: .42),
                          strokeWidth: 1,
                          dashArray: [4, 3],
                        ),
                      ],
                    ),
                    lineBarsData: [
                      LineChartBarData(
                        spots: [
                          for (final sample in points)
                            FlSpot(
                              sample.dateTime.hour.toDouble(),
                              sample.value,
                            ),
                        ],
                        color: accent,
                        barWidth: 2.5,
                        isCurved: true,
                        preventCurveOverShooting: true,
                        dotData: FlDotData(
                          checkToShowDot: (spot, _) =>
                              spot.x == point.dateTime.hour,
                          getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                            radius: 4,
                            color: accent,
                            strokeColor: Colors.white,
                            strokeWidth: 1.5,
                          ),
                        ),
                        belowBarData: BarAreaData(
                          show: true,
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              accent.withValues(alpha: .24),
                              accent.withValues(alpha: .03),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  duration: Duration.zero,
                ),
              ),
            ),
            Row(
              children: [
                const Icon(Icons.schedule, color: AppTheme.muted, size: 16),
                Expanded(
                  child: Semantics(
                    label: 'Selecionar hora da curva',
                    child: Slider(
                      value:
                          (selected ??
                                  points.indexWhere(
                                    (sample) =>
                                        sample.dateTime.hour ==
                                        point.dateTime.hour,
                                  ))
                              .clamp(0, points.length - 1)
                              .toDouble(),
                      max: (points.length - 1).toDouble(),
                      divisions: points.length - 1,
                      label: hour,
                      onChanged: (index) =>
                          setState(() => _selected = index.round()),
                    ),
                  ),
                ),
                if (selected != null)
                  IconButton(
                    tooltip: 'Voltar ao horário de referência',
                    onPressed: () => setState(() => _selected = null),
                    icon: const Icon(Icons.restart_alt, size: 19),
                  ),
              ],
            ),
            Text(_fertilityExplanation(point), style: type.bodyMedium),
            const SizedBox(height: 6),
            if (widget.thermalShift) ...[
              Text(
                'Janela encerrada pelo padrão térmico no modelo.',
                style: type.bodySmall?.copyWith(color: AppTheme.muted),
              ),
              const SizedBox(height: 5),
            ],
            Text(
              point.explanation,
              style: type.bodySmall?.copyWith(color: AppTheme.muted),
            ),
          ],
        ),
      ),
    );
  }
}
