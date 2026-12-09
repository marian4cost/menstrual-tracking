enum IntelligenceCyclePhase { menstrual, follicular, ovulatory, luteal }

/// A relative educational scale, never an individual conception probability.
class EducationalFertilityIndex {
  const EducationalFertilityIndex({
    required this.dateTime,
    required this.value,
    required this.hoursFromOvulation,
    required this.windowStart,
    required this.windowEnd,
  });
  final DateTime dateTime;
  final double value;
  final double hoursFromOvulation;
  final DateTime windowStart;
  final DateTime windowEnd;
  bool get isWithinReferenceWindow =>
      !dateTime.isBefore(windowStart) && !dateTime.isAfter(windowEnd);
  String get explanation =>
      'Índice educativo relativo (0–100); não estima sua chance de gravidez '
      'e não orienta contracepção.';
}

/// Qualitative reference profiles, not hormone measurements or lab predictions.
class HormoneEstimate {
  const HormoneEstimate({
    required this.estrogen,
    required this.progesterone,
    required this.lh,
  });
  final double estrogen;
  final double progesterone;
  final double lh;
  String get explanation =>
      'Curvas relativas ilustrativas (0–100), não dosagens hormonais.';
}

class EnergyInsight {
  const EnergyInsight({
    required this.hasSufficientObservations,
    required this.supportingCycles,
    required this.message,
    this.relativeIndex,
    this.suggestSlowingDown = false,
    this.hasRecurringHigherEnergy = false,
  });
  final bool hasSufficientObservations;
  final int supportingCycles;

  /// Relative record-based indicator; null means no supported personal pattern.
  final double? relativeIndex;
  final bool suggestSlowingDown;
  final bool hasRecurringHigherEnergy;
  final String message;
}

class CycleDayInsight {
  const CycleDayInsight({
    required this.date,
    required this.cycleDay,
    required this.phase,
    required this.hormones,
    required this.energy,
    required this.optionalSuggestion,
  });
  final DateTime date;
  final int cycleDay;
  final IntelligenceCyclePhase phase;
  final HormoneEstimate hormones;
  final EnergyInsight energy;
  final String optionalSuggestion;
}
