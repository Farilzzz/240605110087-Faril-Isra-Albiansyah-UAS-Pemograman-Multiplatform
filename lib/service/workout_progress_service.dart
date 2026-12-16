import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';

/// Persisted wall-clock segments continue across background, route exits and
/// process restarts. Manual device-clock changes affect elapsed time: negative
/// deltas are clamped to zero, never subtracting previously accumulated time.
class WorkoutProgressTimer {
  WorkoutProgressTimer({
    Duration initial = Duration.zero,
    Duration Function()? clock,
    DateTime Function()? wallClock,
    DateTime? runStartedAt,
  }) : _accumulated = initial,
       _clock = clock,
       _wallClock = wallClock ?? DateTime.now,
       _started = runStartedAt?.toUtc();

  final Duration Function()? _clock;
  final DateTime Function() _wallClock;
  Duration _accumulated;
  DateTime? _started;
  DateTime get _now => _clock == null
      ? _wallClock().toUtc()
      : DateTime.fromMicrosecondsSinceEpoch(
          _clock().inMicroseconds,
          isUtc: true,
        );
  DateTime? get runStartedAt => _started;
  Duration get accumulated => _accumulated;
  bool get isRunning => _started != null;
  Duration get elapsed {
    final delta = _started == null ? Duration.zero : _now.difference(_started!);
    return _accumulated + (delta.isNegative ? Duration.zero : delta);
  }

  void start() => _started ??= _now;
  void pause() {
    _accumulated = elapsed;
    _started = null;
  }
}

/// Accumulated paused seconds plus an optional running UTC segment.
/// Set keys are database exercise IDs; indexes are zero based.
class WorkoutProgress {
  WorkoutProgress({
    required this.sessionId,
    this.elapsedSeconds = 0,
    this.runStartedAt,
    this.progressStatus = 'paused',
    Map<String, Set<int>> completedSets = const {},
  }) : completedSets = Map.unmodifiable(
         completedSets.map(
           (key, value) => MapEntry(key, Set<int>.unmodifiable(value)),
         ),
       );

  final int sessionId;
  final int elapsedSeconds;
  final DateTime? runStartedAt;
  final String progressStatus;
  final Map<String, Set<int>> completedSets;

  factory WorkoutProgress.fromMap(Map<String, Object?> row) {
    final decoded =
        jsonDecode(row['completed_sets'] as String? ?? '{}')
            as Map<String, dynamic>;
    return WorkoutProgress(
      sessionId: row['session_id'] as int,
      elapsedSeconds: row['elapsed_seconds'] as int? ?? 0,
      runStartedAt: row['progress_status'] == 'running'
          ? DateTime.tryParse(row['run_started_at'] as String? ?? '')?.toUtc()
          : null,
      progressStatus: row['progress_status'] as String? ?? 'paused',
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
  Future<DatabaseExecutor> get _db async =>
      _executor ?? await _helper.progressExecutor;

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
        INSERT INTO workout_progress (session_id, elapsed_seconds, completed_sets, run_started_at, progress_status)
        SELECT ?, ?, ?, ?, ? WHERE EXISTS (
          SELECT 1 FROM workout_sessions WHERE id = ? AND status IN ('planned', 'active')
        )
        ON CONFLICT(session_id) DO UPDATE SET
          elapsed_seconds = excluded.elapsed_seconds,
          completed_sets = excluded.completed_sets,
          run_started_at = excluded.run_started_at,
          progress_status = excluded.progress_status
        WHERE EXISTS (SELECT 1 FROM workout_sessions WHERE id = ? AND status IN ('planned', 'active'))
      ''',
        [
          progress.sessionId,
          progress.elapsedSeconds,
          progress.encodedSets,
          progress.runStartedAt?.toUtc().toIso8601String(),
          progress.progressStatus,
          progress.sessionId,
          progress.sessionId,
        ],
      );
    });
    _pending = next.catchError((Object _) {});
    return next;
  }
}
