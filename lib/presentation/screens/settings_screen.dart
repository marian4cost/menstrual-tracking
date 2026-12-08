import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../providers/cycle_providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(cycleDataProvider).asData?.value.profile;
    final type = Theme.of(context).textTheme;
    final goal = switch (profile?.goal) {
      CycleGoal.trackCycle => 'Acompanhar ciclo',
      CycleGoal.conceive => 'Engravidar',
      CycleGoal.avoidPregnancy => 'Evitar gravidez',
      null => '—',
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Configurações e sobre')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (profile != null) ...[
            Text('Seu perfil', style: type.titleLarge),
            const SizedBox(height: 10),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.flag_outlined),
                    title: const Text('Objetivo'),
                    subtitle: Text(goal),
                  ),
                  ListTile(
                    leading: const Icon(Icons.event_outlined),
                    title: const Text('Início informado na configuração'),
                    subtitle: Text(
                      DateFormat.yMMMMd('pt_BR')
                          .format(profile.lastPeriodStart),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.timelapse_outlined),
                    title: const Text('Durações informadas'),
                    subtitle: Text(
                      '${profile.averageCycleLength} dias de ciclo · ${profile.averageBleedingLength} dias de fluxo',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
          Text('Sobre as estimativas', style: type.titleLarge),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, color: AppTheme.plum),
                  const SizedBox(height: 8),
                  Text('Aviso médico', style: type.titleMedium),
                  const SizedBox(height: 6),
                  const Text(
                    'Os valores horários são uma interpolação educativa de modelos estatísticos de fertilidade por dia. '
                    'Eles não medem sua probabilidade individual de gravidez e não substituem orientação médica nem métodos contraceptivos clínicos.',
                  ),
                  const SizedBox(height: 9),
                  const Text(
                    'Temperatura, muco e testes de LH são indícios que podem mudar a estimativa. '
                    'A data e a hora exibidas têm incerteza, inclusive com registros completos.',
                  ),
                  const SizedBox(height: 11),
                  Text(
                    'Referências: Wilcox et al. (1995, 2000) e Colombo & Masarotto (2000).',
                    style: type.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Card(
            child: ListTile(
              leading: Icon(Icons.phone_android),
              title: Text('Diário local'),
              subtitle: Text(
                'O Lume armazena seus registros no aparelho e funciona sem internet.',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
