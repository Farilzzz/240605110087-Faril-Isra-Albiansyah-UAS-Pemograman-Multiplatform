import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';

/// Monotonic active-time accumulator. Paused/background time is never counted.
class WorkoutProgressTimer {
  WorkoutProgressTimer({
    Duration initial = Duration.zero,
    Duration Function()? clock,
  }) : _accumulated = initial,
       _clock = clock {
    _watch.start();
  }

  final Stopwatch _watch = Stopwatch();
  final Duration Function()? _clock;
  Duration _accumulated;
  Duration? _started;
  Duration get _now => _clock?.call() ?? _watch.elapsed;
  bool get isRunning => _started != null;
  Duration get elapsed =>
      _accumulated + (_started == null ? Duration.zero : _now - _started!);

  void start() => _started ??= _now;
  void pause() {
    _accumulated = elapsed;
    _started = null;
  }
}

/// Only acknowledged active seconds are restored, always paused after reopening.
/// Set keys are database exercise IDs; indexes are zero based.
class WorkoutProgress {
  WorkoutProgress({
    required this.sessionId,
    this.elapsedSeconds = 0,
    Map<String, Set<int>> completedSets = const {},
  }) : completedSets = Map.unmodifiable(
         completedSets.map(
           (key, value) => MapEntry(key, Set<int>.unmodifiable(value)),
         ),
       );

  final int sessionId;
  final int elapsedSeconds;
  final Map<String, Set<int>> completedSets;

  factory WorkoutProgress.fromMap(Map<String, Object?> row) {
    final decoded =
        jsonDecode(row['completed_sets'] as String? ?? '{}')
            as Map<String, dynamic>;
    return WorkoutProgress(
      sessionId: row['session_id'] as int,
      elapsedSeconds: row['elapsed_seconds'] as int? ?? 0,
      completedSets: decoded.map(
        (key, value) => MapEntry(key, (value as List).cast<int>().toSet()),
      ),
    );
  }

  String get encodedSets => jsonEncode(
    completedSets.map((key, value) => MapEntry(key, value.toList()..sort())),
  );
}

class WorkoutProgressService {
  WorkoutProgressService({
    DatabaseHelper? databaseHelper,
    DatabaseExecutor? executor,
  }) : _helper = databaseHelper ?? DatabaseHelper.instance,
       _executor = executor;

  final DatabaseHelper _helper;
  final DatabaseExecutor? _executor;
  Future<void> _pending = Future<void>.value();
  Future<DatabaseExecutor> get _db async => _executor ?? await _helper.database;

  Future<WorkoutProgress> load(int sessionId) async {
    final rows = await (await _db).query(
      'workout_progress',
      where: 'session_id = ?',
      whereArgs: [sessionId],
      limit: 1,
    );
    return rows.isEmpty
        ? WorkoutProgress(sessionId: sessionId)
        : WorkoutProgress.fromMap(rows.first);
  }

  /// Serialize snapshots. The SQL refuses late autosaves for completed sessions.
  /// UPSERT updates in place, without REPLACE's delete-and-reinsert semantics.
  Future<void> save(WorkoutProgress progress) {
    if (progress.elapsedSeconds < 0) {
      return Future.error(ArgumentError('Durasi tidak boleh negatif.'));
    }
    final next = _pending.then((_) async {
      await (await _db).rawInsert(
        '''
        INSERT INTO workout_progress (session_id, elapsed_seconds, completed_sets)
        SELECT ?, ?, ? WHERE EXISTS (
          SELECT 1 FROM workout_sessions WHERE id = ? AND status = 'planned'
        )
        ON CONFLICT(session_id) DO UPDATE SET
          elapsed_seconds = excluded.elapsed_seconds,
          completed_sets = excluded.completed_sets
        WHERE EXISTS (SELECT 1 FROM workout_sessions WHERE id = ? AND status = 'planned')
      ''',
        [
          progress.sessionId,
          progress.elapsedSeconds,
          progress.encodedSets,
          progress.sessionId,
          progress.sessionId,
        ],
      );
    });
    _pending = next.catchError((Object _) {});
    return next;
  }
}
