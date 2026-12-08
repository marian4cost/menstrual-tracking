import 'dart:convert';

import '../../domain/entities/cycle_entity.dart';
import '../../domain/entities/daily_log_entity.dart';
import '../../domain/services/cycle_prediction_engine.dart';
import '../local/app_database.dart';

enum CycleGoal { trackCycle, conceive, avoidPregnancy }

class CycleProfile {
  const CycleProfile({
    required this.lastPeriodStart,
    required this.averageCycleLength,
    required this.averageBleedingLength,
    required this.goal,
  });

  final DateTime lastPeriodStart;
  final int averageCycleLength;
  final int averageBleedingLength;
  final CycleGoal goal;

  Map<String, Object> toJson() => {
    'lastPeriodStart': _day(lastPeriodStart).toIso8601String(),
    'averageCycleLength': averageCycleLength,
    'averageBleedingLength': averageBleedingLength,
    'goal': goal.name,
  };

  factory CycleProfile.fromJson(Map<String, dynamic> json) => CycleProfile(
    lastPeriodStart: DateTime.parse(json['lastPeriodStart'] as String),
    averageCycleLength: json['averageCycleLength'] as int,
    averageBleedingLength: json['averageBleedingLength'] as int,
    goal: CycleGoal.values.byName(json['goal'] as String),
  );
}

class LocalCycleData {
  LocalCycleData({
    required this.profile,
    required List<CycleEntity> cycles,
    required List<DailyLogEntity> logs,
  }) : cycles = List.unmodifiable(cycles),
       logs = List.unmodifiable(logs);

  final CycleProfile? profile;
  final List<CycleEntity> cycles;
  final List<DailyLogEntity> logs;
}

DateTime _day(DateTime value) => DateTime(value.year, value.month, value.day);

DateTime _plusDays(DateTime value, int days) =>
    DateTime(value.year, value.month, value.day + days);

int _daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

bool _isPeriod(FlowIntensity flow) =>
    flow == FlowIntensity.light ||
    flow == FlowIntensity.medium ||
    flow == FlowIntensity.heavy;

class LocalCycleRepository {
  LocalCycleRepository(this.database);

  final AppDatabase database;
  final _engine = const CyclePredictionEngine();

  /// A single SQL statement observes all tables in the same SQLite snapshot.
  /// Drift invalidates it once each transaction has committed.
  Stream<LocalCycleData> watchData() => database
      .customSelect(
        "SELECT 'profile' AS kind, value AS payload FROM app_settings WHERE key = 'profile' "
        "UNION ALL SELECT 'cycle', payload FROM cycle_rows "
        "UNION ALL SELECT 'log', payload FROM daily_log_rows",
        readsFrom: {
          database.appSettings,
          database.cycleRows,
          database.dailyLogRows,
        },
      )
      .watch()
      .map((rows) {
        CycleProfile? profile;
        final cycles = <CycleEntity>[];
        final logs = <DailyLogEntity>[];
        for (final row in rows) {
          final json =
              jsonDecode(row.read<String>('payload')) as Map<String, dynamic>;
          switch (row.read<String>('kind')) {
            case 'profile':
              profile = CycleProfile.fromJson(json);
            case 'cycle':
              cycles.add(_decodeCycle(json));
            case 'log':
              logs.add(_decodeLog(json));
          }
        }
        cycles.sort((a, b) => a.startDate.compareTo(b.startDate));
        logs.sort((a, b) => a.date.compareTo(b.date));
        return LocalCycleData(profile: profile, cycles: cycles, logs: logs);
      });

  Future<void> saveLog(DailyLogEntity log) => database.transaction(() async {
    await _putLog(log);
    await _reconcile();
  });

  /// Changes only menstrual flow; symptoms, notes and biomarkers are preserved.
  Future<void> setPeriodDays(Map<DateTime, bool> edits) =>
      database.transaction(() async {
        for (final edit in edits.entries) {
          final date = _day(edit.key);
          final row = await (database.select(
            database.dailyLogRows,
          )..where((table) => table.date.equals(date))).getSingleOrNull();
          final previous = row == null
              ? DailyLogEntity(date: date)
              : _decodeLog(jsonDecode(row.payload) as Map<String, dynamic>);
          final json = _encodeLog(previous);
          json['flowIntensity'] =
              (edit.value
                      ? (_isPeriod(previous.flowIntensity)
                            ? previous.flowIntensity
                            : FlowIntensity.medium)
                      : (_isPeriod(previous.flowIntensity)
                            ? FlowIntensity.none
                            : previous.flowIntensity))
                  .name;
          await _putLog(_decodeLog(json));
        }
        await _reconcile();
      });

  Future<void> completeOnboarding(CycleProfile profile) => database.transaction(
    () async {
      if (profile.averageCycleLength < 21 ||
          profile.averageCycleLength > 40 ||
          profile.averageBleedingLength < 1 ||
          profile.averageBleedingLength > 14 ||
          _day(profile.lastPeriodStart).isAfter(_day(DateTime.now()))) {
        throw ArgumentError('Dados de ciclo inválidos.');
      }
      await database
          .into(database.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'profile',
              value: jsonEncode(profile.toJson()),
            ),
          );
      // The entered date is observed. The average does not register extra flow.
      final date = _day(profile.lastPeriodStart);
      final row = await (database.select(
        database.dailyLogRows,
      )..where((table) => table.date.equals(date))).getSingleOrNull();
      final previous = row == null
          ? DailyLogEntity(date: date)
          : _decodeLog(jsonDecode(row.payload) as Map<String, dynamic>);
      if (!_isPeriod(previous.flowIntensity)) {
        final json = _encodeLog(previous)
          ..['flowIntensity'] = FlowIntensity.medium.name;
        await _putLog(_decodeLog(json));
      }
      await _reconcile();
    },
  );

  Future<void> _putLog(DailyLogEntity log) => database
      .into(database.dailyLogRows)
      .insertOnConflictUpdate(
        DailyLogRowsCompanion.insert(
          date: _day(log.date),
          payload: jsonEncode(_encodeLog(log)),
        ),
      )
      .then((_) {});

  /// Rebuilds episodes from actual bleeding, allowing retroactive start moves.
  /// Short pauses stay in one episode; spotting never creates a cycle.
  Future<void> _reconcile() async {
    final rows = await database.select(database.dailyLogRows).get();
    final logs =
        rows
            .map(
              (row) =>
                  _decodeLog(jsonDecode(row.payload) as Map<String, dynamic>),
            )
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    final starts = <DateTime>[];
    DateTime? previousBleeding;
    for (final log in logs.where((log) => _isPeriod(log.flowIntensity))) {
      if (starts.isEmpty ||
          (_daysBetween(previousBleeding!, log.date) > 2 &&
              _daysBetween(starts.last, log.date) >= 14)) {
        starts.add(_day(log.date));
      }
      previousBleeding = log.date;
    }
    final setting = await (database.select(
      database.appSettings,
    )..where((table) => table.key.equals('profile'))).getSingleOrNull();
    final profile = setting == null
        ? null
        : CycleProfile.fromJson(
            jsonDecode(setting.value) as Map<String, dynamic>,
          );
    final cycles = <CycleEntity>[];
    for (var i = 0; i < starts.length; i++) {
      final next = i + 1 < starts.length ? starts[i + 1] : null;
      final cycleLogs = logs
          .where(
            (log) =>
                !log.date.isBefore(starts[i]) &&
                (next == null || log.date.isBefore(next)),
          )
          .toList();
      cycles.add(
        _engine.predictCycle(
          startDate: starts[i],
          endDate: next,
          history: cycles,
          logs: cycleLogs,
          fallbackCycleLength: profile?.averageCycleLength ?? 28,
        ),
      );
    }
    await database.delete(database.cycleRows).go();
    await database.batch((batch) {
      batch.insertAll(
        database.cycleRows,
        cycles
            .map(
              (cycle) => CycleRowsCompanion.insert(
                startDate: cycle.startDate,
                payload: jsonEncode(_encodeCycle(cycle)),
              ),
            )
            .toList(),
      );
    });
  }
}

Map<String, dynamic> _encodeLog(DailyLogEntity log) => {
  'date': _day(log.date).toIso8601String(),
  'flowIntensity': log.flowIntensity.name,
  'cervicalMucus': log.cervicalMucus.name,
  'lhTestResult': log.lhTestResult.name,
  'basalBodyTemp': log.basalBodyTemp,
  'intercourse': log.intercourse.name,
  'symptoms': log.symptoms,
  'moods': log.moods,
  'notes': log.notes,
  'biomarkerRecordedAt': log.biomarkerRecordedAt?.toIso8601String(),
};

DailyLogEntity _decodeLog(Map<String, dynamic> json) => DailyLogEntity(
  date: DateTime.parse(json['date'] as String),
  flowIntensity: FlowIntensity.values.byName(json['flowIntensity'] as String),
  cervicalMucus: CervicalMucus.values.byName(json['cervicalMucus'] as String),
  lhTestResult: LhTestResult.values.byName(json['lhTestResult'] as String),
  basalBodyTemp: (json['basalBodyTemp'] as num?)?.toDouble(),
  intercourse: Intercourse.values.byName(json['intercourse'] as String),
  symptoms: (json['symptoms'] as List<dynamic>).cast<String>(),
  moods: (json['moods'] as List<dynamic>).cast<String>(),
  notes: json['notes'] as String,
  biomarkerRecordedAt: json['biomarkerRecordedAt'] == null
      ? null
      : DateTime.parse(json['biomarkerRecordedAt'] as String),
);

Map<String, dynamic> _encodeCycle(CycleEntity cycle) => {
  'id': cycle.id,
  'startDate': cycle.startDate.toIso8601String(),
  'endDate': cycle.endDate?.toIso8601String(),
  'predictedOvulationDate': cycle.predictedOvulationDate.toIso8601String(),
  'confirmedOvulationDate': cycle.confirmedOvulationDate?.toIso8601String(),
  'cycleLength': cycle.cycleLength,
  'lutealPhaseLength': cycle.lutealPhaseLength,
  'lhBasedOvulation': cycle.lhBasedOvulation,
};

CycleEntity _decodeCycle(Map<String, dynamic> json) => CycleEntity(
  id: json['id'] as String,
  startDate: DateTime.parse(json['startDate'] as String),
  endDate: json['endDate'] == null
      ? null
      : DateTime.parse(json['endDate'] as String),
  predictedOvulationDate: DateTime.parse(
    json['predictedOvulationDate'] as String,
  ),
  confirmedOvulationDate: json['confirmedOvulationDate'] == null
      ? null
      : DateTime.parse(json['confirmedOvulationDate'] as String),
  cycleLength: json['cycleLength'] as int,
  lutealPhaseLength: json['lutealPhaseLength'] as int,
  lhBasedOvulation: json['lhBasedOvulation'] as bool? ?? false,
);
