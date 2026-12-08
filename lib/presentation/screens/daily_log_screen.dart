import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/cycle_providers.dart';

class DailyLogScreen extends ConsumerStatefulWidget {
  const DailyLogScreen({super.key, required this.date});
  final DateTime date;
  @override
  ConsumerState<DailyLogScreen> createState() => _DailyLogScreenState();
}

class _DailyLogScreenState extends ConsumerState<DailyLogScreen> {
  final _form = GlobalKey<FormState>();
  final _temperature = TextEditingController();
  final _notes = TextEditingController();
  FlowIntensity _flow = FlowIntensity.none;
  CervicalMucus _mucus = CervicalMucus.none;
  LhTestResult _lh = LhTestResult.notTested;
  Intercourse _intercourse = Intercourse.none;
  final Set<String> _symptoms = {};
  final Set<String> _moods = {};
  DateTime? _recordedAt;
  bool _initialized = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _temperature.dispose();
    _notes.dispose();
    super.dispose();
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  void _load(List<DailyLogEntity> logs) {
    if (_initialized) return;
    _initialized = true;
    for (final log in logs) {
      if (!_sameDay(log.date, widget.date)) continue;
      _flow = log.flowIntensity;
      _mucus = log.cervicalMucus;
      _lh = log.lhTestResult;
      _intercourse = log.intercourse;
      _temperature.text =
          log.basalBodyTemp?.toStringAsFixed(2).replaceAll('.', ',') ?? '';
      _notes.text = log.notes;
      _symptoms.addAll(log.symptoms);
      _moods.addAll(log.moods);
      _recordedAt = log.biomarkerRecordedAt;
      break;
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(cycleRepositoryProvider)
          .saveLog(
            DailyLogEntity(
              date: DateTime(
                widget.date.year,
                widget.date.month,
                widget.date.day,
              ),
              flowIntensity: _flow,
              cervicalMucus: _mucus,
              lhTestResult: _lh,
              basalBodyTemp: _temperature.text.trim().isEmpty
                  ? null
                  : double.parse(_temperature.text.trim().replaceAll(',', '.')),
              intercourse: _intercourse,
              symptoms: _symptoms.toList(),
              moods: _moods.toList(),
              notes: _notes.text,
              biomarkerRecordedAt: _recordedAt,
            ),
          );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _error = 'Não foi possível salvar seu registro. Tente novamente.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(cycleDataProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Meu registro')),
      body: data.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Não foi possível carregar seus registros.'),
              TextButton(
                onPressed: () => ref.invalidate(cycleDataProvider),
                child: const Text('Tentar novamente'),
              ),
            ],
          ),
        ),
        data: (value) {
          _load(value.logs);
          return Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                Text(
                  '${widget.date.day.toString().padLeft(2, '0')} de ${_months[widget.date.month - 1]}',
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
                const SizedBox(height: 24),
                _section(
                  'Menstruação',
                  Icons.water_drop_outlined,
                  _choices(
                    FlowIntensity.values,
                    _flow,
                    ['Nenhum', 'Escape', 'Leve', 'Médio', 'Intenso'],
                    (v) => setState(() => _flow = v),
                    const Color(0xFFA33B62),
                  ),
                ),
                _section(
                  'Muco cervical',
                  Icons.opacity_rounded,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _choices(
                        CervicalMucus.values,
                        _mucus,
                        [
                          'Não observei',
                          'Seco',
                          'Pegajoso',
                          'Cremoso',
                          'Clara de ovo',
                        ],
                        (v) => setState(() => _mucus = v),
                        const Color(0xFF256D67),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Transparente e elástico, como clara de ovo, pode indicar aproximação da ovulação.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
                _section(
                  'Teste de ovulação · LH',
                  Icons.science_outlined,
                  _choices(
                    LhTestResult.values,
                    _lh,
                    ['Não realizado', 'Negativo', 'Positivo', 'Pico'],
                    (v) => setState(() => _lh = v),
                    const Color(0xFF632F49),
                  ),
                ),
                if (_lh == LhTestResult.positive || _lh == LhTestResult.peak)
                  const Card(
                    color: Color(0xFFE9E0F3),
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'Um resultado positivo ou pico de LH recalibra a hora estimada de ovulação. Adicione o horário da observação para ajustar a referência.',
                      ),
                    ),
                  ),
                if (_mucus == CervicalMucus.eggWhite ||
                    _lh != LhTestResult.notTested ||
                    _recordedAt != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        OutlinedButton.icon(
                          icon: const Icon(Icons.schedule_rounded),
                          label: Text(
                            _recordedAt == null
                                ? 'Horário da observação (opcional)'
                                : 'Observado às ${TimeOfDay.fromDateTime(_recordedAt!).format(context)}',
                          ),
                          onPressed: () async {
                            final time = await showTimePicker(
                              context: context,
                              initialTime: _recordedAt == null
                                  ? TimeOfDay.now()
                                  : TimeOfDay.fromDateTime(_recordedAt!),
                            );
                            if (time != null) {
                              setState(
                                () => _recordedAt = DateTime(
                                  widget.date.year,
                                  widget.date.month,
                                  widget.date.day,
                                  time.hour,
                                  time.minute,
                                ),
                              );
                            }
                          },
                        ),
                        if (_recordedAt != null)
                          TextButton(
                            onPressed: () => setState(() => _recordedAt = null),
                            child: const Text('Remover horário'),
                          ),
                        const Text(
                          'Horário local da medição de LH ou observação do muco clara de ovo.',
                          style: TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                _section(
                  'Temperatura basal',
                  Icons.thermostat_outlined,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextFormField(
                        controller: _temperature,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Temperatura ao acordar',
                          hintText: '36,50',
                          suffixText: '°C',
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return null;
                          }
                          final n = double.tryParse(
                            value.trim().replaceAll(',', '.'),
                          );
                          return n == null || !n.isFinite || n < 34 || n > 42
                              ? 'Informe uma temperatura entre 34 e 42 °C.'
                              : null;
                        },
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Meça antes de levantar, em horário semelhante. Uma leitura isolada não indica ovulação.',
                        style: TextStyle(fontSize: 12),
                      ),
                      const SizedBox(height: 16),
                      SevenDayTemperatureChart(
                        logs: value.logs,
                        date: widget.date,
                      ),
                    ],
                  ),
                ),
                _section(
                  'Relação sexual',
                  Icons.favorite_border_rounded,
                  _choices(
                    Intercourse.values,
                    _intercourse,
                    ['Não registrei', 'Com proteção', 'Sem proteção'],
                    (v) => setState(() => _intercourse = v),
                    const Color(0xFFA33B62),
                  ),
                ),
                _section(
                  'Sinais do corpo',
                  Icons.spa_outlined,
                  _multiChips(
                    [
                      ...{
                        'Cólica',
                        'Dor de cabeça',
                        'Inchaço',
                        'Seios sensíveis',
                        'Acne',
                        'Cansaço',
                        'Dor lombar',
                        ..._symptoms,
                      },
                    ],
                    _symptoms,
                    const Color(0xFF256D67),
                  ),
                ),
                _section(
                  'Meu humor',
                  Icons.sentiment_satisfied_alt_rounded,
                  _multiChips(
                    [
                      ...{
                        'Feliz',
                        'Calma',
                        'Sensível',
                        'Ansiosa',
                        'Irritada',
                        'Triste',
                        'Disposta',
                        ..._moods,
                      },
                    ],
                    _moods,
                    const Color(0xFF632F49),
                  ),
                ),
                _section(
                  'Um espaço para você',
                  Icons.edit_note_rounded,
                  TextFormField(
                    controller: _notes,
                    maxLines: 4,
                    maxLength: 2000,
                    decoration: const InputDecoration(
                      hintText: 'Sono, rotina ou algo que queira lembrar…',
                      alignLabelWithHint: true,
                    ),
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check_rounded),
                  label: Text(_saving ? 'Salvando…' : 'Salvar meu registro'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _section(String title, IconData icon, Widget child) => Padding(
    padding: const EdgeInsets.only(bottom: 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 21, color: const Color(0xFF632F49)),
            const SizedBox(width: 8),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
          ],
        ),
        const SizedBox(height: 12),
        child,
      ],
    ),
  );

  Widget _choices<T>(
    List<T> values,
    T selected,
    List<String> labels,
    ValueChanged<T> change,
    Color color,
  ) => Wrap(
    spacing: 8,
    runSpacing: 4,
    children: List.generate(
      values.length,
      (i) => ChoiceChip(
        label: Text(labels[i]),
        selected: selected == values[i],
        selectedColor: color.withValues(alpha: .15),
        onSelected: (_) => change(values[i]),
      ),
    ),
  );

  Widget _multiChips(List<String> values, Set<String> selected, Color color) =>
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: values
            .map(
              (item) => FilterChip(
                label: Text(item),
                selected: selected.contains(item),
                selectedColor: color.withValues(alpha: .15),
                onSelected: (on) => setState(() {
                  on ? selected.add(item) : selected.remove(item);
                }),
              ),
            )
            .toList(),
      );
}

const _months = [
  'janeiro',
  'fevereiro',
  'março',
  'abril',
  'maio',
  'junho',
  'julho',
  'agosto',
  'setembro',
  'outubro',
  'novembro',
  'dezembro',
];

class SevenDayTemperatureChart extends StatelessWidget {
  const SevenDayTemperatureChart({
    super.key,
    required this.logs,
    required this.date,
  });
  final List<DailyLogEntity> logs;
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final end = DateTime(date.year, date.month, date.day);
    final start = DateTime(end.year, end.month, end.day - 6);
    final spots = <FlSpot>[];
    for (var i = 0; i < 7; i++) {
      final day = DateTime(start.year, start.month, start.day + i);
      final matches = logs.where(
        (l) =>
            l.date.year == day.year &&
            l.date.month == day.month &&
            l.date.day == day.day &&
            l.basalBodyTemp != null,
      );
      spots.add(
        matches.isEmpty
            ? FlSpot.nullSpot
            : FlSpot(i.toDouble(), matches.last.basalBodyTemp!),
      );
    }
    if (spots.every((s) => s.isNull())) {
      return const SizedBox(
        height: 90,
        child: Center(
          child: Text(
            'Suas últimas 7 temperaturas aparecerão aqui.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12),
          ),
        ),
      );
    }
    final values = spots.where((s) => !s.isNull()).map((s) => s.y).toList()
      ..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Últimos 7 dias · °C', style: TextStyle(fontSize: 12)),
        const SizedBox(height: 12),
        SizedBox(
          height: 120,
          child: LineChart(
            LineChartData(
              minX: 0,
              maxX: 6,
              minY: values.first - .15,
              maxY: values.last + .15,
              borderData: FlBorderData(show: false),
              gridData: const FlGridData(show: false),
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
                    reservedSize: 38,
                    interval: .2,
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: 1,
                    getTitlesWidget: (v, meta) => Text(
                      '${DateTime(start.year, start.month, start.day + v.toInt()).day}',
                      style: const TextStyle(fontSize: 10),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Dias sem medição aparecem como lacunas.',
          style: TextStyle(fontSize: 11),
        ),
      ],
    );
  }
}
