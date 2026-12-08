/// Stable persistence identifiers; labels may change without changing saved data.
class DailyLogOption {
  const DailyLogOption(this.id, this.label);
  final String id;
  final String label;
}

class DailyLogGroup {
  const DailyLogGroup(this.id, this.label, this.options);
  final String id;
  final String label;
  final List<DailyLogOption> options;
}

const dailyLogCatalog = <DailyLogGroup>[
  DailyLogGroup('flow', 'Fluxo Menstrual', [
    DailyLogOption('light', 'Leve'),
    DailyLogOption('medium', 'Médio'),
    DailyLogOption('heavy', 'Intenso'),
    DailyLogOption('spotting', 'Escape (Spotting)'),
  ]),
  DailyLogGroup('sex_libido', 'Sexo e Libido', [
    DailyLogOption('none', 'Não fiz sexo'),
    DailyLogOption('protected', 'Sexo com proteção'),
    DailyLogOption('unprotected', 'Sexo sem proteção'),
    DailyLogOption('oral', 'Sexo oral'),
    DailyLogOption('anal', 'Sexo anal'),
    DailyLogOption('masturbation', 'Masturbação'),
    DailyLogOption('sensual_touch', 'Toque sensual'),
    DailyLogOption('sex_toys', 'Brinquedos sexuais'),
    DailyLogOption('orgasm', 'Orgasmo'),
    DailyLogOption('high_libido', 'Libido alta'),
    DailyLogOption('neutral_libido', 'Libido neutra'),
    DailyLogOption('low_libido', 'Libido baixa'),
  ]),
  DailyLogGroup('moods', 'Humor (Emoções)', [
    DailyLogOption('calm', 'Calma'),
    DailyLogOption('happy', 'Feliz'),
    DailyLogOption('energetic', 'Energética'),
    DailyLogOption('joyful', 'Alegre'),
    DailyLogOption('mood_swings', 'Mudanças de humor'),
    DailyLogOption('irritated', 'Irritada'),
    DailyLogOption('sad', 'Triste'),
    DailyLogOption('anxious', 'Ansiosa'),
    DailyLogOption('discouraged', 'Desanimada'),
    DailyLogOption('guilty', 'Culpada'),
    DailyLogOption('obsessive_thoughts', 'Pensamentos obsessivos'),
    DailyLogOption('low_energy', 'Pouca energia'),
    DailyLogOption('apathetic', 'Apática'),
    DailyLogOption('confused', 'Confusa'),
    DailyLogOption('self_critical', 'Muito autocrítica'),
  ]),
  DailyLogGroup('symptoms', 'Sintomas Físicos', [
    DailyLogOption('well', 'Está tudo bem'),
    DailyLogOption('cramps', 'Cólicas'),
    DailyLogOption('tender_breasts', 'Seios sensíveis'),
    DailyLogOption('headache', 'Dor de cabeça'),
    DailyLogOption('acne', 'Acne'),
    DailyLogOption('back_pain', 'Dor nas costas'),
    DailyLogOption('fatigue', 'Fadiga'),
    DailyLogOption('cravings', 'Desejos (compulsão alimentar)'),
    DailyLogOption('insomnia', 'Insônia'),
    DailyLogOption('abdominal_pain', 'Dor abdominal'),
    DailyLogOption('vaginal_itching', 'Coceira vaginal'),
    DailyLogOption('vaginal_dryness', 'Ressecamento vaginal'),
  ]),
  DailyLogGroup('discharge', 'Secreção Vaginal', [
    DailyLogOption('none', 'Sem secreção'),
    DailyLogOption('pasty', 'Pastosa'),
    DailyLogOption('watery', 'Aquosa'),
    DailyLogOption('sticky', 'Viscosa'),
    DailyLogOption('egg_white', 'Clara de ovo'),
    DailyLogOption('spotting', 'Sangramento de escape'),
    DailyLogOption('unusual', 'Corrimento incomum'),
    DailyLogOption('clumpy_white', 'Branca grumosa'),
    DailyLogOption('gray', 'Cinza'),
  ]),
  DailyLogGroup('digestion', 'Digestão e Fezes', [
    DailyLogOption('nausea', 'Náusea'),
    DailyLogOption('bloating', 'Inchaço'),
    DailyLogOption('constipation', 'Prisão de ventre'),
    DailyLogOption('diarrhea', 'Diarreia'),
  ]),
  DailyLogGroup('tests', 'Testes de Ovulação (LH) e Gravidez', [
    DailyLogOption('lh_not_tested', 'Ovulação: Não fiz testes'),
    DailyLogOption('lh_positive', 'Teste: positivo'),
    DailyLogOption('lh_negative', 'Teste: negativo'),
    DailyLogOption('pregnancy_not_tested', 'Gravidez: Não fiz testes'),
    DailyLogOption('pregnancy_positive', 'Positivo'),
    DailyLogOption('pregnancy_negative', 'Negativo'),
    DailyLogOption('pregnancy_faint', 'Linha fraca'),
  ]),
  DailyLogGroup('exercise', 'Atividade Física', [
    DailyLogOption('none', 'Não me exercitei'),
    DailyLogOption('yoga', 'Ioga'),
    DailyLogOption('gym', 'Academia'),
    DailyLogOption('aerobic_dance', 'Aeróbica e dança'),
    DailyLogOption('swimming', 'Natação'),
    DailyLogOption('team_sports', 'Esportes de equipe'),
    DailyLogOption('running', 'Corrida'),
    DailyLogOption('cycling', 'Ciclismo'),
    DailyLogOption('walking', 'Caminhada'),
  ]),
  DailyLogGroup('other', 'Outros & Métricas', [
    DailyLogOption('travel', 'Viagem'),
    DailyLogOption('stress', 'Estresse'),
    DailyLogOption('meditation', 'Meditação'),
    DailyLogOption('journaling', 'Registros em diário'),
    DailyLogOption('kegel', 'Exercícios de Kegel'),
    DailyLogOption('breathing', 'Exercícios de respiração'),
    DailyLogOption('illness_injury', 'Doença ou ferimento'),
    DailyLogOption('alcohol', 'Álcool'),
  ]),
];

/// Null [DailyLogEntity.details] means a legacy editor did not supply these fields.
class DailyLogDetails {
  const DailyLogDetails({
    this.selections = const {},
    this.waterLiters,
    this.weightKg,
  });
  final Map<String, List<String>> selections;
  final double? waterLiters;
  final double? weightKg;
}
