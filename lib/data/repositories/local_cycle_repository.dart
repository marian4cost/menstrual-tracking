import 'dart:convert';

import '../../core/date_utils.dart';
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
    'lastPeriodStart': civilDate(lastPeriodStart).toIso8601String(),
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
    final row =
        await (database.select(database.dailyLogRows)
              ..where((table) => table.date.equals(civilDate(log.date))))
            .getSingleOrNull();
    final json = _encodeLog(log);
    if (log.details == null && row != null) {
      final previous = jsonDecode(row.payload) as Map<String, dynamic>;
      json['details'] = previous['details'];
      // A legacy editor can still edit cervical mucus. Keep its grouped value
      // consistent if the previous record already had a discharge selection.
      final details = json['details'] as Map<String, dynamic>?;
      final selections = details?['selections'] as Map<String, dynamic>?;
      if (selections != null) {
        void sync(
          String group,
          String field,
          List<String> ids,
          bool Function(String) belongs,
        ) {
          if (selections.containsKey(group) && previous[field] != json[field]) {
            selections[group] = [
              ...(selections[group] as List<dynamic>).cast<String>().where(
                (id) => !belongs(id),
              ),
              ...ids,
            ];
          }
        }

        sync(
          'flow',
          'flowIntensity',
          log.flowIntensity == FlowIntensity.none
              ? []
              : [log.flowIntensity.name],
          (_) => true,
        );
        sync('tests', 'lhTestResult', [
          switch (log.lhTestResult) {
            LhTestResult.notTested => 'lh_not_tested',
            LhTestResult.negative => 'lh_negative',
            _ => 'lh_positive',
          },
        ], (id) => id.startsWith('lh_'));
        sync('sex_libido', 'intercourse', [
          log.intercourse.name,
        ], (id) => ['none', 'protected', 'unprotected'].contains(id));
        if (selections.containsKey('discharge') &&
            previous['cervicalMucus'] != json['cervicalMucus']) {
          if (log.cervicalMucus == CervicalMucus.dry) {
            selections.remove('discharge');
          } else {
            selections['discharge'] = [
              switch (log.cervicalMucus) {
                CervicalMucus.eggWhite => 'egg_white',
                CervicalMucus.creamy => 'pasty',
                CervicalMucus.sticky => 'sticky',
                _ => 'none',
              },
            ];
          }
        }
      }
    }
    await _putLog(_decodeLog(json));
    await _reconcile();
  });

  /// Changes only menstrual flow; symptoms, notes and biomarkers are preserved.
  Future<void> setPeriodDays(Map<DateTime, bool> edits) =>
      database.transaction(() async {
        for (final edit in edits.entries) {
          final date = civilDate(edit.key);
          final row = await (database.select(
            database.dailyLogRows,
          )..where((table) => table.date.equals(date))).getSingleOrNull();
          final previous = row == null
              ? DailyLogEntity(date: date)
              : _decodeLog(jsonDecode(row.payload) as Map<String, dynamic>);
          final json = _encodeLog(previous);
          final flow = edit.value
              ? (_isPeriod(previous.flowIntensity)
                    ? previous.flowIntensity
                    : FlowIntensity.medium)
              : (_isPeriod(previous.flowIntensity)
                    ? FlowIntensity.none
                    : previous.flowIntensity);
          _setFlow(json, flow);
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
          civilDate(profile.lastPeriodStart)
              .isAfter(civilDate(DateTime.now()))) {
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
      final date = civilDate(profile.lastPeriodStart);
      final row = await (database.select(
        database.dailyLogRows,
      )..where((table) => table.date.equals(date))).getSingleOrNull();
      final previous = row == null
          ? DailyLogEntity(date: date)
          : _decodeLog(jsonDecode(row.payload) as Map<String, dynamic>);
      if (!_isPeriod(previous.flowIntensity)) {
        final json = _encodeLog(previous);
        _setFlow(json, FlowIntensity.medium);
        await _putLog(_decodeLog(json));
      }
      await _reconcile();
    },
  );

  Future<void> _putLog(DailyLogEntity log) => database
      .into(database.dailyLogRows)
      .insertOnConflictUpdate(
        DailyLogRowsCompanion.insert(
          date: civilDate(log.date),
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
          (civilDaysBetween(previousBleeding!, log.date) > 2 &&
              civilDaysBetween(starts.last, log.date) >= 14)) {
        starts.add(civilDate(log.date));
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
  'payloadVersion': 2,
  'date': civilDate(log.date).toIso8601String(),
  'flowIntensity': _effectiveFlow(log).name,
  'cervicalMucus': _effectiveMucus(log).name,
  'lhTestResult': _effectiveLh(log).name,
  'basalBodyTemp': _validMetric(log.basalBodyTemp, 'Temperatura basal'),
  'intercourse': _effectiveIntercourse(log).name,
  'symptoms': log.symptoms,
  'moods': log.moods,
  'notes': log.notes,
  'biomarkerRecordedAt': log.biomarkerRecordedAt?.toIso8601String(),
  'details': log.details == null
      ? null
      : {
          'selections': log.details!.selections,
          'waterLiters': _validMetric(log.details!.waterLiters, 'Água'),
          'weightKg': _validMetric(log.details!.weightKg, 'Peso'),
        },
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
  details: _decodeDetails(json['details'] as Map<String, dynamic>?),
  biomarkerRecordedAt: json['biomarkerRecordedAt'] == null
      ? null
      : DateTime.parse(json['biomarkerRecordedAt'] as String),
);

double? _validMetric(double? value, String name) {
  if (value != null && (!value.isFinite || value < 0)) {
    throw ArgumentError.value(value, name, 'Deve ser finito e não negativo.');
  }
  return value;
}

/// Keep the legacy field and its optional catalog mirror in sync on flow edits.
void _setFlow(Map<String, dynamic> json, FlowIntensity flow) {
  if (json['flowIntensity'] == flow.name) return;
  json['flowIntensity'] = flow.name;
  final details = json['details'] as Map<String, dynamic>?;
  final selections = details?['selections'] as Map<String, dynamic>?;
  if (details != null && selections != null && selections.containsKey('flow')) {
    json['details'] = {
      ...details,
      'selections': {
        ...selections,
        'flow': flow == FlowIntensity.none ? <String>[] : [flow.name],
      },
    };
  }
}

FlowIntensity _effectiveFlow(DailyLogEntity log) {
  final values = log.details?.selections['flow'];
  if (values == null) return log.flowIntensity;
  for (final flow in [
    FlowIntensity.heavy,
    FlowIntensity.medium,
    FlowIntensity.light,
    FlowIntensity.spotting,
  ]) {
    if (values.contains(flow.name)) return flow;
  }
  return FlowIntensity.none;
}

LhTestResult _effectiveLh(DailyLogEntity log) {
  final values = log.details?.selections['tests'];
  if (values == null || !values.any((id) => id.startsWith('lh_'))) {
    return log.lhTestResult;
  }
  if (values.contains('lh_positive')) {
    return log.lhTestResult == LhTestResult.peak
        ? LhTestResult.peak
        : LhTestResult.positive;
  }
  if (values.contains('lh_negative')) return LhTestResult.negative;
  return LhTestResult.notTested;
}

Intercourse _effectiveIntercourse(DailyLogEntity log) {
  final values = log.details?.selections['sex_libido'];
  if (values == null) return log.intercourse;
  if (values.contains('unprotected')) return Intercourse.unprotected;
  if (values.contains('protected')) return Intercourse.protected;
  if (values.contains('none')) return Intercourse.none;
  return log.intercourse;
}

CervicalMucus _effectiveMucus(DailyLogEntity log) {
  final discharge = log.details?.selections['discharge'];
  if (discharge == null) return log.cervicalMucus;
  if (discharge.contains('egg_white')) return CervicalMucus.eggWhite;
  if (discharge.contains('pasty')) return CervicalMucus.creamy;
  if (discharge.contains('sticky')) return CervicalMucus.sticky;
  return CervicalMucus.none;
}

DailyLogDetails? _decodeDetails(Map<String, dynamic>? json) => json == null
    ? null
    : DailyLogDetails(
        selections: Map.unmodifiable({
          for (final entry
              in (json['selections'] as Map<String, dynamic>? ?? {}).entries)
            entry.key: List<String>.unmodifiable(
              (entry.value as List<dynamic>).cast<String>(),
            ),
        }),
        waterLiters: (json['waterLiters'] as num?)?.toDouble(),
        weightKg: (json['weightKg'] as num?)?.toDouble(),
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
