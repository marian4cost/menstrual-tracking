import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/local/app_database.dart';
import '../../data/repositories/local_cycle_repository.dart';

export '../../data/repositories/local_cycle_repository.dart';
export '../../domain/entities/cycle_entity.dart';
export '../../domain/entities/daily_log_entity.dart';
export '../../domain/entities/hourly_fertility_point.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(() => unawaited(database.close()));
  return database;
});

final cycleRepositoryProvider = Provider<LocalCycleRepository>(
  (ref) => LocalCycleRepository(ref.watch(databaseProvider)),
);

final cycleDataProvider = StreamProvider<LocalCycleData>(
  (ref) => ref.watch(cycleRepositoryProvider).watchData(),
);

final clockProvider = StreamProvider<DateTime>((ref) async* {
  yield DateTime.now();
  yield* Stream.periodic(const Duration(seconds: 30), (_) => DateTime.now());
});
