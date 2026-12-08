import 'daily_log_catalog.dart';

export 'daily_log_catalog.dart';

enum FlowIntensity { none, spotting, light, medium, heavy }

enum CervicalMucus { none, dry, sticky, creamy, eggWhite }

enum LhTestResult { notTested, negative, positive, peak }

enum Intercourse { none, protected, unprotected }

class DailyLogEntity {
  const DailyLogEntity({
    required this.date,
    this.flowIntensity = FlowIntensity.none,
    this.cervicalMucus = CervicalMucus.none,
    this.lhTestResult = LhTestResult.notTested,
    this.basalBodyTemp,
    this.intercourse = Intercourse.none,
    this.symptoms = const [],
    this.moods = const [],
    this.notes = '',
    this.biomarkerRecordedAt,
    this.details,
  });

  final DateTime date;
  final FlowIntensity flowIntensity;
  final CervicalMucus cervicalMucus;
  final LhTestResult lhTestResult;
  final double? basalBodyTemp;
  final Intercourse intercourse;
  final List<String> symptoms;
  final List<String> moods;
  final String notes;
  final DateTime? biomarkerRecordedAt;

  /// Extended fields. Null preserves stored details when using a legacy editor.
  final DailyLogDetails? details;
}
