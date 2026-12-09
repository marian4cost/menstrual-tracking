import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/date_utils.dart';
import '../../core/theme/app_theme.dart';
import '../providers/cycle_providers.dart';
import '../providers/cycle_view.dart';

class DailyLogScreen extends ConsumerStatefulWidget {
  const DailyLogScreen({super.key, required this.date});
  final DateTime date;
  @override
  ConsumerState<DailyLogScreen> createState() => _DailyLogScreenState();
}

class _DailyLogScreenState extends ConsumerState<DailyLogScreen>
    with WidgetsBindingObserver {
  final _search = TextEditingController();
  final _temperature = TextEditingController();
  final _water = TextEditingController();
  final _weight = TextEditingController();
  final _notes = TextEditingController();
  final _scroll = ScrollController();
  final _selections = <String, Set<String>>{};
  final _legacySymptoms = <String>{};
  final _legacyMoods = <String>{};
  final _legacyOptions = <String, Set<String>>{};
  late DateTime _date;
  late LocalCycleRepository _repository;
  DailyLogEntity? _original;
  DateTime? _recordedAt;
  LhTestResult _lh = LhTestResult.notTested;
  Timer? _debounce;
  Future<void> _queue = Future.value();
  bool _loaded = false;
  bool _dirty = false;
  bool _saving = false;
  bool _leaving = false;
  bool _allowPop = false;
  bool _disposing = false;
  int _revision = 0;
  int _activeWrites = 0;
  double? _lastWater;
  double? _lastWeight;
  double? _lastTemperature;
  String? _error;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _date = civilDate(widget.date);
    _repository = ref.read(cycleRepositoryProvider);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      unawaited(_commit());
    }
  }

  @override
  void dispose() {
    _disposing = true;
    _debounce?.cancel();
    // Covers removal by a parent route as well as the guarded back navigation.
    if (_loaded && _dirty && _numericError() == null) {
      unawaited(_commit());
    }
    WidgetsBinding.instance.removeObserver(this);
    for (final controller in [_search, _temperature, _water, _weight, _notes]) {
      controller.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  String _normalize(String input) {
    var result = input.toLowerCase().trim();
    const accents = 'áàâãäéèêëíìîïóòôõöúùûüç';
    const plain = 'aaaaaeeeeiiiiooooouuuuc';
    for (var i = 0; i < accents.length; i++) {
      result = result.replaceAll(accents[i], plain[i]);
    }
    return result.replaceAll(RegExp(r'[\u0300-\u036f]'), '');
  }

  void _hydrate(List<DailyLogEntity> logs) {
    if (_loaded) return;
    _loaded = true;
    _original = null;
    for (final log in logs) {
      if (sameCivilDay(log.date, _date)) {
        _original = log;
        break;
      }
    }
    final log = _original ?? DailyLogEntity(date: _date);
    _selections.clear();
    for (final entry
        in (log.details?.selections ?? <String, List<String>>{}).entries) {
      _selections[entry.key] = entry.value.toSet();
    }
    void seed(String group, Iterable<String> ids) =>
        _selections.putIfAbsent(group, () => ids.toSet());
    seed(
      'flow',
      log.flowIntensity == FlowIntensity.none ? [] : [log.flowIntensity.name],
    );
    seed(
      'sex_libido',
      log.intercourse == Intercourse.none ? [] : [log.intercourse.name],
    );
    seed(
      'tests',
      log.lhTestResult == LhTestResult.notTested
          ? []
          : [
              log.lhTestResult == LhTestResult.negative
                  ? 'lh_negative'
                  : 'lh_positive',
            ],
    );
    // Dry mucus has no equivalent catalog item; keep it in its legacy field.
    if (log.cervicalMucus != CervicalMucus.dry) {
      seed('discharge', switch (log.cervicalMucus) {
        CervicalMucus.eggWhite => ['egg_white'],
        CervicalMucus.creamy => ['pasty'],
        CervicalMucus.sticky => ['sticky'],
        _ => <String>[],
      });
    }
    _legacyOptions.clear();
    _legacySymptoms
      ..clear()
      ..addAll(log.symptoms);
    _legacyMoods
      ..clear()
      ..addAll(log.moods);
    for (final group in dailyLogCatalog.where(
      (g) => g.id == 'symptoms' || g.id == 'moods',
    )) {
      final legacy = group.id == 'symptoms' ? log.symptoms : log.moods;
      _legacyOptions[group.id] = legacy
          .where((v) => !group.options.any((o) => _equivalent(o.label, v)))
          .toSet();
      seed(
        group.id,
        group.options
            .where((o) => legacy.any((v) => _equivalent(o.label, v)))
            .map((o) => o.id),
      );
    }
    _lastTemperature = log.basalBodyTemp;
    _lastWater = log.details?.waterLiters;
    _lastWeight = log.details?.weightKg;
    _temperature.text = _decimal(log.basalBodyTemp);
    _water.text = _decimal(log.details?.waterLiters);
    _weight.text = _decimal(log.details?.weightKg);
    _notes.text = log.notes;
    _recordedAt = log.biomarkerRecordedAt;
    _lh = log.lhTestResult;
    _dirty = false;
    _error = null;
  }

  bool _equivalent(String label, String old) {
    final a = _normalize(label);
    final b = _normalize(old);
    return a == b ||
        (a == 'colicas' && b == 'colica') ||
        (a == 'dor nas costas' && b == 'dor lombar') ||
        (a == 'fadiga' && b == 'cansaco') ||
        (a == 'energetica' && b == 'disposta');
  }

  String _decimal(double? value) =>
      value?.toString().replaceAll('.', ',') ?? '';
  double? _parse(TextEditingController controller) =>
      double.tryParse(controller.text.trim().replaceAll(',', '.'));
  String? _validateMetric(
    TextEditingController c,
    double min,
    double max,
    String label,
  ) {
    if (c.text.trim().isEmpty) return null;
    final value = _parse(c);
    return value == null || !value.isFinite || value < min || value > max
        ? '$label: informe de $min a $max.'
        : null;
  }

  String? _numericError() =>
      _validateMetric(_water, 0, 20, 'Água (L)') ??
      _validateMetric(_weight, 1, 500, 'Peso (kg)') ??
      _validateMetric(_temperature, 34, 42, 'Temperatura (°C)');

  DailyLogEntity _snapshot() {
    List<String> legacy(String group, Set<String> values) {
      final catalog = dailyLogCatalog.firstWhere((g) => g.id == group);
      return {
        ...values.where((v) {
          final matches = catalog.options.where((o) => _equivalent(o.label, v));
          return matches.isEmpty ||
              matches.any((o) => _selections[group]?.contains(o.id) ?? false);
        }),
        ...catalog.options
            .where(
              (o) =>
                  (_selections[group]?.contains(o.id) ?? false) &&
                  !values.any((v) => _equivalent(o.label, v)),
            )
            .map((o) => o.label),
      }.toList();
    }

    double? metric(
      TextEditingController c,
      double? previous,
      double min,
      double max,
    ) => _validateMetric(c, min, max, '') == null ? _parse(c) : previous;
    _lastTemperature = metric(_temperature, _lastTemperature, 34, 42);
    _lastWater = metric(_water, _lastWater, 0, 20);
    _lastWeight = metric(_weight, _lastWeight, 1, 500);
    final flow = _selections['flow'] ?? {};
    final effectiveFlow = [
      FlowIntensity.heavy,
      FlowIntensity.medium,
      FlowIntensity.light,
      FlowIntensity.spotting,
    ].where((value) => flow.contains(value.name));
    final sex = _selections['sex_libido'] ?? {};
    final discharge = _selections['discharge'];
    return DailyLogEntity(
      date: _date,
      flowIntensity: effectiveFlow.isEmpty
          ? FlowIntensity.none
          : effectiveFlow.first,
      intercourse: sex.contains('unprotected')
          ? Intercourse.unprotected
          : sex.contains('protected')
          ? Intercourse.protected
          : Intercourse.none,
      cervicalMucus: discharge == null
          ? (_original?.cervicalMucus ?? CervicalMucus.none)
          : discharge.contains('egg_white')
          ? CervicalMucus.eggWhite
          : discharge.contains('pasty')
          ? CervicalMucus.creamy
          : discharge.contains('sticky')
          ? CervicalMucus.sticky
          : CervicalMucus.none,
      lhTestResult: _lh,
      basalBodyTemp: _lastTemperature,
      notes: _notes.text,
      symptoms: legacy('symptoms', _legacySymptoms),
      moods: legacy('moods', _legacyMoods),
      biomarkerRecordedAt: _recordedAt,
      details: DailyLogDetails(
        selections: {
          for (final entry in _selections.entries)
            entry.key: entry.value.toList(),
        },
        waterLiters: _lastWater,
        weightKg: _lastWeight,
      ),
    );
  }

  void _changed({bool immediate = false}) {
    setState(() {
      _dirty = true;
      _revision++;
    });
    _debounce?.cancel();
    if (immediate) {
      unawaited(_commit(validate: false));
    } else {
      _debounce = Timer(
        const Duration(milliseconds: 550),
        () => unawaited(_commit()),
      );
    }
  }

  Future<bool> _commit({bool validate = true}) async {
    _debounce?.cancel();
    if (!_loaded) return true;
    final numericError = _numericError();
    if (validate && numericError != null) {
      if (mounted && !_disposing) setState(() => _error = numericError);
      return false;
    }
    if (!_dirty) {
      await _queue;
      return _error == null;
    }
    final snapshot = _snapshot();
    _activeWrites++;
    final revision = _revision;
    var succeeded = false;
    if (mounted && !_disposing) {
      setState(() {
        _saving = true;
        _error = null;
      });
    }
    final operation = _queue.then((_) async {
      try {
        await _repository.saveLog(snapshot);
        succeeded = true;
        if (mounted && !_disposing && revision == _revision) {
          setState(() {
            _original = snapshot;
            _dirty = numericError != null;
            _error = numericError;
          });
        }
      } catch (_) {
        if (mounted && !_disposing) {
          setState(() {
            _dirty = true;
            _error = 'Não foi possível salvar. Seus ajustes continuam aqui.';
          });
        }
      }
    });
    _queue = operation;
    await operation;
    _activeWrites--;
    if (mounted && !_disposing) setState(() => _saving = _activeWrites > 0);
    return succeeded && numericError == null;
  }

  Future<void> _leave() async {
    if (_leaving) return;
    setState(() => _leaving = true);
    FocusScope.of(context).unfocus();
    final saved = await _commit();
    if (!mounted) return;
    if (saved) {
      setState(() => _allowPop = true);
      await WidgetsBinding.instance.endOfFrame;
      if (mounted) Navigator.of(context).pop();
    } else {
      setState(() => _leaving = false);
    }
  }

  Future<void> _move(int offset) async {
    if (_leaving) return;
    final target = addCivilDays(_date, offset);
    if (target.isAfter(civilDate(DateTime.now()))) return;
    setState(() => _leaving = true);
    FocusScope.of(context).unfocus();
    final saved = await _commit();
    if (!mounted) return;
    if (saved) {
      setState(() {
        _date = target;
        _loaded = false;
        _leaving = false;
        _query = '';
        _search.clear();
      });
      if (_scroll.hasClients) _scroll.jumpTo(0);
    } else {
      setState(() => _leaving = false);
    }
  }

  void _toggle(String group, String id, bool selected) {
    unawaited(HapticFeedback.lightImpact());
    final values = _selections.putIfAbsent(group, () => {});
    if (group == 'tests') {
      final prefix = id.startsWith('lh_') ? 'lh_' : 'pregnancy_';
      values.removeWhere((v) => v.startsWith(prefix));
      if (selected) values.add(id);
      if (prefix == 'lh_') {
        _lh = !selected || id == 'lh_not_tested'
            ? LhTestResult.notTested
            : id == 'lh_negative'
            ? LhTestResult.negative
            : LhTestResult.positive;
      }
    } else {
      if (selected) {
        values.add(id);
      } else {
        values.remove(id);
      }
      if (selected && group == 'sex_libido') {
        const acts = {'protected', 'unprotected', 'oral', 'anal'};
        if (id == 'none') {
          values.removeAll(acts);
        } else if (acts.contains(id)) {
          values.remove('none');
        }
      }
      if (selected && ['exercise', 'discharge', 'symptoms'].contains(group)) {
        final none = group == 'symptoms' ? 'well' : 'none';
        if (id == none) {
          values
            ..clear()
            ..add(id);
        } else {
          values.remove(none);
        }
      }
    }
    _changed(immediate: true);
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: _recordedAt == null
          ? TimeOfDay.now()
          : TimeOfDay.fromDateTime(_recordedAt!),
    );
    if (time != null && mounted) {
      _recordedAt = DateTime(
        _date.year,
        _date.month,
        _date.day,
        time.hour,
        time.minute,
      );
      _changed(immediate: true);
    }
  }

  bool get _canEdit => !_leaving && !_date.isAfter(civilDate(DateTime.now()));

  bool _matches(String text) =>
      _query.isEmpty || _normalize(text).contains(_query);

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(cycleDataProvider);
    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) unawaited(_leave());
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Meu registro'),
          leading: IconButton(
            tooltip: 'Voltar',
            onPressed: _leaving ? null : _leave,
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Text(
                  _saving
                      ? 'Salvando…'
                      : _error != null
                      ? 'Pendente'
                      : _dirty
                      ? 'Editando…'
                      : 'Salvo',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          ],
        ),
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
            _hydrate(value.logs);
            final view = CycleView(value);
            final cycle = view.cycleOn(_date);
            final today = sameCivilDay(_date, DateTime.now());
            final groupMatches = dailyLogCatalog
                .where(
                  (group) =>
                      _matches(group.label) ||
                      group.options.any((o) => _matches(o.label)) ||
                      (_legacyOptions[group.id]?.any(_matches) ?? false) ||
                      (group.id == 'tests' && _matches('Pico')) ||
                      (group.id == 'other' &&
                          [
                            'Água',
                            'Peso',
                            'Temperatura basal',
                            'BBT',
                            'Notas',
                          ].any(_matches)),
                )
                .toList();
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Dia anterior',
                        onPressed: _leaving ? null : () => _move(-1),
                        icon: const Icon(Icons.chevron_left_rounded),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              today
                                  ? 'Hoje'
                                  : '${_date.day.toString().padLeft(2, '0')}/${_date.month.toString().padLeft(2, '0')}/${_date.year}',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              cycle == null
                                  ? 'Sem ciclo registrado'
                                  : '${civilDaysBetween(cycle.startDate, _date) + 1}º dia do ciclo${view.isProjected(cycle) ? ' estimado' : ''}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Próximo dia',
                        onPressed: today || _leaving ? null : () => _move(1),
                        icon: const Icon(Icons.chevron_right_rounded),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: TextField(
                    key: const ValueKey('diary-search'),
                    controller: _search,
                    decoration: InputDecoration(
                      hintText: 'Buscar sintomas, humor ou métricas',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Limpar busca',
                              onPressed: () => setState(() {
                                _search.clear();
                                _query = '';
                              }),
                              icon: const Icon(Icons.close_rounded),
                            ),
                    ),
                    onChanged: (v) {
                      setState(() => _query = _normalize(v));
                      if (_scroll.hasClients) _scroll.jumpTo(0);
                    },
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: Material(
                      color: Theme.of(context).colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(16),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                _error!,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                            TextButton(
                              onPressed: () => _commit(),
                              child: const Text('Tentar salvar'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: ListView(
                    key: const ValueKey('diary-groups'),
                    controller: _scroll,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                    children: [
                      if (_query.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Como você está se sentindo hoje?',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '${view.phaseOn(_date).label} · ${_selections.values.fold<int>(0, (n, items) => n + items.length)} sinais registrados',
                                style: const TextStyle(fontSize: 12),
                              ),
                              const SizedBox(height: 5),
                              const Text(
                                'Toque para registrar. Seus ajustes são salvos automaticamente.',
                                style: TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      if (groupMatches.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'Nenhum resultado. Tente outro termo.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ...groupMatches.map(
                        (group) => _groupCard(group, value.logs),
                      ),
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        onPressed: _leaving ? null : _leave,
                        icon: const Icon(Icons.check_rounded),
                        label: const Text('Salvar meu registro'),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _groupCard(DailyLogGroup group, List<DailyLogEntity> logs) {
    final showAll = _matches(group.label);
    final options = group.options
        .where((o) => showAll || _matches(o.label))
        .toList();
    final color = group.id == 'flow'
        ? AppTheme.rose
        : ['discharge', 'exercise', 'digestion'].contains(group.id)
        ? AppTheme.fertile
        : AppTheme.lilacInk;
    final icon = switch (group.id) {
      'flow' => Icons.water_drop_outlined,
      'sex_libido' => Icons.favorite_outline,
      'moods' => Icons.sentiment_satisfied_alt_rounded,
      'symptoms' => Icons.spa_outlined,
      'discharge' => Icons.opacity_rounded,
      'digestion' => Icons.restaurant_outlined,
      'tests' => Icons.science_outlined,
      'exercise' => Icons.directions_run_rounded,
      _ => Icons.edit_note_rounded,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: color, size: 21),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      group.label,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 7,
                runSpacing: 5,
                children: [
                  ...options.map(
                    (o) => FilterChip(
                      key: ValueKey('diary-${group.id}-${o.id}'),
                      label: Text(o.label),
                      selected: _selections[group.id]?.contains(o.id) ?? false,
                      selectedColor: color.withValues(alpha: .15),
                      shape: const StadiumBorder(),
                      onSelected: !_canEdit
                          ? null
                          : (selected) => _toggle(group.id, o.id, selected),
                    ),
                  ),
                  ...(_legacyOptions[group.id] ?? <String>{})
                      .where((v) => showAll || _matches(v))
                      .map(
                        (label) => FilterChip(
                          key: ValueKey('diary-legacy-${group.id}-$label'),
                          label: Text(label),
                          shape: const StadiumBorder(),
                          selectedColor: color.withValues(alpha: .15),
                          selected:
                              (group.id == 'symptoms'
                                      ? _legacySymptoms
                                      : _legacyMoods)
                                  .contains(label),
                          onSelected: !_canEdit
                              ? null
                              : (selected) {
                                  final values = group.id == 'symptoms'
                                      ? _legacySymptoms
                                      : _legacyMoods;
                                  selected
                                      ? values.add(label)
                                      : values.remove(label);
                                  unawaited(HapticFeedback.lightImpact());
                                  _changed(immediate: true);
                                },
                        ),
                      ),
                  if (group.id == 'tests' && (showAll || _matches('Pico')))
                    FilterChip(
                      key: const ValueKey('diary-lh-peak'),
                      label: const Text('Pico'),
                      selected: _lh == LhTestResult.peak,
                      shape: const StadiumBorder(),
                      selectedColor: color.withValues(alpha: .15),
                      onSelected: !_canEdit
                          ? null
                          : (selected) {
                              _selections
                                  .putIfAbsent('tests', () => {})
                                  .removeWhere((v) => v.startsWith('lh_'));
                              if (selected) {
                                _selections['tests']!.add('lh_positive');
                              }
                              _lh = selected
                                  ? LhTestResult.peak
                                  : LhTestResult.notTested;
                              unawaited(HapticFeedback.lightImpact());
                              _changed(immediate: true);
                            },
                    ),
                ],
              ),
              if ((group.id == 'tests' || group.id == 'discharge') &&
                  (_lh != LhTestResult.notTested ||
                      (_selections['discharge']?.contains('egg_white') ??
                          false) ||
                      _recordedAt != null) &&
                  (_query.isEmpty || showAll || _matches('horário'))) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: !_canEdit ? null : _pickTime,
                  icon: const Icon(Icons.schedule_rounded),
                  label: Text(
                    _recordedAt == null
                        ? 'Horário da observação (opcional)'
                        : 'Observado às ${TimeOfDay.fromDateTime(_recordedAt!).format(context)}',
                  ),
                ),
                if (_recordedAt != null)
                  TextButton(
                    onPressed: !_canEdit
                        ? null
                        : () {
                            _recordedAt = null;
                            _changed(immediate: true);
                          },
                    child: const Text('Remover horário'),
                  ),
              ],
              if (group.id == 'other') ...[
                if (showAll || _matches('Água'))
                  _metricField(_water, 'Água', 'L', 0, 20, 'diary-water'),
                if (showAll || _matches('Peso'))
                  _metricField(_weight, 'Peso', 'kg', 1, 500, 'diary-weight'),
                if (showAll || _matches('Temperatura basal BBT')) ...[
                  _metricField(
                    _temperature,
                    'Temperatura basal',
                    '°C',
                    34,
                    42,
                    'diary-temperature',
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Meça ao acordar, antes de levantar. Uma leitura isolada não indica ovulação.',
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  SevenDayTemperatureChart(logs: logs, date: _date),
                ],
                if (showAll || _matches('Notas'))
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: TextFormField(
                      key: const ValueKey('diary-notes'),
                      enabled: _canEdit,
                      controller: _notes,
                      minLines: 3,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        labelText: 'Notas',
                        hintText: 'Sono, rotina ou algo que queira lembrar…',
                      ),
                      onChanged: (_) => _changed(),
                      onTapOutside: (_) {
                        FocusScope.of(context).unfocus();
                        unawaited(_commit());
                      },
                    ),
                  ),
              ],
              if (group.id == 'flow')
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: Text(
                    'Se houver mais de um fluxo, a maior intensidade orienta o registro do dia.',
                    style: TextStyle(fontSize: 11),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metricField(
    TextEditingController controller,
    String label,
    String unit,
    double min,
    double max,
    String key,
  ) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: TextFormField(
      key: ValueKey(key),
      enabled: _canEdit,
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      autovalidateMode: AutovalidateMode.onUserInteraction,
      decoration: InputDecoration(labelText: label, suffixText: unit),
      validator: (_) => _validateMetric(controller, min, max, label),
      onChanged: (_) => _changed(),
      onFieldSubmitted: (_) => unawaited(_commit()),
      onTapOutside: (_) {
        FocusScope.of(context).unfocus();
        unawaited(_commit());
      },
    ),
  );
}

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
