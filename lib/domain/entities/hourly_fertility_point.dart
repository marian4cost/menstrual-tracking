enum FertilityLevel { low, medium, high, peak }

class HourlyFertilityPoint {
  const HourlyFertilityPoint({
    required this.dateTime,
    required this.hoursFromOvulation,
    required this.probabilityPercentage,
    required this.fertilityLevel,
  });

  final DateTime dateTime;
  final double hoursFromOvulation;

  /// Theoretical fertility index; never an individual pregnancy risk.
  final double probabilityPercentage;
  final FertilityLevel fertilityLevel;
}
