class CycleEntity {
  const CycleEntity({
    required this.id,
    required this.startDate,
    this.endDate,
    required this.predictedOvulationDate,
    this.confirmedOvulationDate,
    this.cycleLength = 28,
    this.lutealPhaseLength = 14,
    this.lhBasedOvulation = false,
  });

  final String id;
  final DateTime startDate;

  /// Exclusive date of the next observed cycle start, null for an active cycle.
  final DateTime? endDate;
  final DateTime predictedOvulationDate;

  /// Retrospective temperature-based estimate, not a clinical confirmation.
  final DateTime? confirmedOvulationDate;
  final int cycleLength;
  final int lutealPhaseLength;
  final bool lhBasedOvulation;
}
