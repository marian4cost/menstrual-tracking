import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../providers/cycle_providers.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _form = GlobalKey<FormState>();
  final _cycleLength = TextEditingController(text: '28');
  final _bleedingLength = TextEditingController(text: '5');
  DateTime? _lastPeriod;
  CycleGoal _goal = CycleGoal.trackCycle;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _cycleLength.dispose();
    _bleedingLength.dispose();
    super.dispose();
  }

  Future<void> _pickPeriod() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _lastPeriod ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      helpText: 'Início da última menstruação',
    );
    if (date != null && mounted) setState(() => _lastPeriod = date);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_lastPeriod == null) {
      setState(
        () => _error = 'Escolha o primeiro dia da sua última menstruação.',
      );
      return;
    }
    final cycle = int.parse(_cycleLength.text);
    final bleeding = int.parse(_bleedingLength.text);
    if (bleeding > cycle) {
      setState(() => _error = 'A menstruação deve durar menos que o ciclo.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(cycleRepositoryProvider)
          .completeOnboarding(
            CycleProfile(
              lastPeriodStart: _lastPeriod!,
              averageCycleLength: cycle,
              averageBleedingLength: bleeding,
              goal: _goal,
            ),
          );
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Não foi possível salvar. Tente novamente.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final lastPeriod = _lastPeriod;
    final dateLabel = lastPeriod == null
        ? 'Início da última menstruação'
        : 'Última menstruação: ${lastPeriod.day.toString().padLeft(2, '0')}/'
              '${lastPeriod.month.toString().padLeft(2, '0')}/${lastPeriod.year}';

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: AppTheme.heroGradient,
                      border: Border.all(color: AppTheme.border),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const CircleAvatar(
                              radius: 18,
                              backgroundColor: AppTheme.plum,
                              child: Icon(
                                Icons.brightness_3,
                                color: AppTheme.peach,
                                size: 19,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text('Lume', style: textTheme.titleLarge),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Semantics(
                          header: true,
                          child: Text(
                            'Configure seu ciclo',
                            style: textTheme.headlineMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          OutlinedButton(
                            onPressed: _saving ? null : _pickPeriod,
                            style: OutlinedButton.styleFrom(
                              backgroundColor: AppTheme.flowSoft,
                              minimumSize: const Size(0, 52),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              side: const BorderSide(color: AppTheme.border),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.calendar_month_rounded,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Expanded(child: Text(dateLabel)),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  size: 18,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          _durationFields(),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Semantics(
                    header: true,
                    child: Text('Seu objetivo', style: textTheme.titleLarge),
                  ),
                  const SizedBox(height: 12),
                  ...[
                    (
                      CycleGoal.trackCycle,
                      Icons.spa_outlined,
                      'Acompanhar ciclo',
                      'Acompanhar padrões e como me sinto.',
                    ),
                    (
                      CycleGoal.conceive,
                      Icons.favorite_border_rounded,
                      'Engravidar',
                      'Observar minha janela fértil.',
                    ),
                    (
                      CycleGoal.avoidPregnancy,
                      Icons.shield_outlined,
                      'Evitar gravidez',
                      'Registrar o ciclo sem usar as previsões como contraceptivo.',
                    ),
                  ].map((item) {
                    final selected = _goal == item.$1;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        color: selected ? AppTheme.lavender : null,
                        clipBehavior: Clip.antiAlias,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: BorderSide(
                            color: selected
                                ? AppTheme.lilacInk
                                : AppTheme.border,
                          ),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          horizontalTitleGap: 10,
                          selected: selected,
                          enabled: !_saving,
                          selectedColor: AppTheme.lilacInk,
                          onTap: _saving
                              ? null
                              : () => setState(() => _goal = item.$1),
                          title: Text(
                            item.$3,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(item.$4),
                          leading: CircleAvatar(
                            radius: 17,
                            backgroundColor: selected
                                ? Colors.white
                                : AppTheme.background,
                            foregroundColor: selected
                                ? AppTheme.lilacInk
                                : AppTheme.muted,
                            child: Icon(item.$2, size: 19),
                          ),
                          trailing: Icon(
                            selected
                                ? Icons.radio_button_checked
                                : Icons.radio_button_off,
                            size: 20,
                          ),
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.flowSoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Text(
                      'As previsões são estimativas e não devem ser usadas como método contraceptivo. Seus registros ajudam a acompanhar padrões, sem substituir orientação profissional.',
                      style: TextStyle(
                        color: AppTheme.ink,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          _error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: _saving
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Começar'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Seus dados ficam neste aparelho.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _durationFields() => LayoutBuilder(
    builder: (context, constraints) {
      final cycle = TextFormField(
        controller: _cycleLength,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          labelText: 'Duração do ciclo',
          suffixText: 'dias',
        ),
        validator: (v) => _days(v, 21, 40),
      );
      final bleeding = TextFormField(
        controller: _bleedingLength,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          labelText: 'Menstruação',
          suffixText: 'dias',
        ),
        validator: (v) => _days(v, 1, 14),
      );
      final fieldWidth = MediaQuery.textScalerOf(context).scale(14) * 9.5;
      if (constraints.maxWidth < 2 * fieldWidth + 12) {
        return Column(children: [cycle, const SizedBox(height: 12), bleeding]);
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: cycle),
          const SizedBox(width: 12),
          Expanded(child: bleeding),
        ],
      );
    },
  );

  String? _days(String? value, int min, int max) {
    final number = int.tryParse(value ?? '');
    return number == null || number < min || number > max
        ? 'Informe $min a $max dias'
        : null;
  }
}
