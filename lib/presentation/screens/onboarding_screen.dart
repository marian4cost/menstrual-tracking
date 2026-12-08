import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.all(28),
                children: [
                  const SizedBox(height: 24),
                  const Icon(
                    Icons.wb_twilight_rounded,
                    color: Color(0xFFA33B62),
                    size: 56,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Lume',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.displayMedium,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Configure seu ciclo',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: _saving
                        ? null
                        : () async {
                            final date = await showDatePicker(
                              context: context,
                              initialDate: _lastPeriod ?? DateTime.now(),
                              firstDate: DateTime(2000),
                              lastDate: DateTime.now(),
                              helpText: 'Início da última menstruação',
                            );
                            if (date != null && mounted) {
                              setState(() => _lastPeriod = date);
                            }
                          },
                    icon: const Icon(Icons.calendar_month_rounded),
                    label: Text(
                      _lastPeriod == null
                          ? 'Início da última menstruação'
                          : 'Última menstruação: ${_lastPeriod!.day.toString().padLeft(2, '0')}/${_lastPeriod!.month.toString().padLeft(2, '0')}/${_lastPeriod!.year}',
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _cycleLength,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Duração do ciclo',
                            suffixText: 'dias',
                          ),
                          validator: (v) => _days(v, 21, 40),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _bleedingLength,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Menstruação',
                            suffixText: 'dias',
                          ),
                          validator: (v) => _days(v, 1, 14),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  Text(
                    'Seu objetivo',
                    style: Theme.of(context).textTheme.titleLarge,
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
                  ].map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        color: _goal == item.$1
                            ? const Color(0xFFE9E0F3)
                            : null,
                        child: ListTile(
                          selected: _goal == item.$1,
                          onTap: _saving
                              ? null
                              : () => setState(() => _goal = item.$1),
                          title: Text(item.$3),
                          subtitle: Text(item.$4),
                          leading: Icon(item.$2),
                          trailing: Icon(
                            _goal == item.$1
                                ? Icons.radio_button_checked
                                : Icons.radio_button_off,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'As previsões são estimativas e não devem ser usadas como método contraceptivo. Seus registros ajudam a acompanhar padrões, sem substituir orientação profissional.',
                    style: TextStyle(fontSize: 12, height: 1.5),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  const SizedBox(height: 24),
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

  String? _days(String? value, int min, int max) {
    final number = int.tryParse(value ?? '');
    return number == null || number < min || number > max
        ? 'Informe $min a $max dias'
        : null;
  }
}
