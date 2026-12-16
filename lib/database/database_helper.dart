import 'package:path/path.dart';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import '../service/workout_reminder.dart';
import '../model/local_workout_log.dart';
import '../model/workout_session.dart';
import '../model/workout_exercise.dart';

/// SQLite DatabaseHelper untuk catatan latihan lokal di perangkat.
/// Menggunakan parameterized queries (whereArgs) untuk mencegah SQL injection.
class DatabaseHelper {
  static const String databaseName = 'local_workout_database.db';
  static const int databaseVersion = 7;
  static const String tableName = 'local_workout_logs';
  static const String sessionTableName = 'workout_sessions';
  static const String exerciseTableName = 'workout_exercises';

  static const String columnId = 'id';
  static const String columnExerciseName = 'exercise_name';
  static const String columnSets = 'sets';
  static const String columnReps = 'reps';
  static const String columnWeight = 'weight';
  static const String columnWorkoutDate = 'workout_date';
  static const String columnNotes = 'notes';
  static const String columnExerciseId = 'exercise_id';

  // Kolom tabel workout_sessions
  static const String columnSessionId = 'id';
  static const String columnSessionTitle = 'title';
  static const String columnSessionScheduledDate = 'scheduled_date';
  static const String columnSessionStatus = 'status';
  static const String columnSessionCreatedAt = 'created_at';
  static const String columnSessionCompletedAt = 'completed_at';
  static const String columnSessionReminderEnabled = 'reminder_enabled';
  static const String columnSessionReminderAt = 'reminder_at';

  // Kolom tabel workout_exercises
  static const String columnExId = 'id';
  static const String columnExSessionId = 'session_id';
  static const String columnExApiId = 'exercise_api_id';
  static const String columnExName = 'exercise_name';
  static const String columnExTargetMuscle = 'target_muscle';
  static const String columnExEquipment = 'equipment';
  static const String columnExSets = 'sets';
  static const String columnExReps = 'reps';
  static const String columnExWeight = 'weight';
  static const String columnExNotes = 'notes';
  static const String columnExPosition = 'position';

  static final DatabaseHelper instance = DatabaseHelper._internal();
  static Database? _database;
  static Future<Database>? _opening;
  static WorkoutReminder? reminderService;
  static final ValueNotifier<String?> reminderWarning = ValueNotifier(null);
  final DatabaseExecutor? _injectedExecutor;
  final WorkoutReminder? _injectedReminder;

  DatabaseHelper._internal()
    : _injectedExecutor = null,
      _injectedReminder = null;

  DatabaseHelper({WorkoutReminder? reminderService})
    : _injectedExecutor = null,
      _injectedReminder = reminderService;

  /// Konstruktor pengujian untuk injeksi DatabaseExecutor
  DatabaseHelper.withExecutor(
    DatabaseExecutor executor, {
    WorkoutReminder? reminderService,
  }) : _injectedExecutor = executor,
       _injectedReminder = reminderService;

  Future<DatabaseExecutor> get progressExecutor => _effectiveExecutor;

  Future<DatabaseExecutor> get _effectiveExecutor async {
    if (_injectedExecutor != null) {
      return _injectedExecutor;
    }
    return database;
  }

  Future<Database> get database async {
    if (_database != null) return _database!;
    final opening = _opening ??= _initDatabase();
    try {
      return _database = await opening;
    } finally {
      if (identical(_opening, opening)) _opening = null;
    }
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, databaseName);

    return await openDatabase(
      path,
      version: databaseVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await _onCreate(db, version);
        await createProgressTable(db);
      },
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $tableName (
        $columnId INTEGER PRIMARY KEY AUTOINCREMENT,
        $columnExerciseName TEXT NOT NULL,
        $columnSets INTEGER NOT NULL,
        $columnReps INTEGER NOT NULL,
        $columnWeight REAL NOT NULL,
        $columnWorkoutDate TEXT NOT NULL,
        $columnNotes TEXT,
        $columnExerciseId TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE $sessionTableName (
        $columnSessionId INTEGER PRIMARY KEY AUTOINCREMENT,
        $columnSessionTitle TEXT NOT NULL,
        $columnSessionScheduledDate TEXT NOT NULL,
        $columnSessionStatus TEXT NOT NULL,
        $columnSessionCreatedAt TEXT NOT NULL,
        $columnSessionCompletedAt TEXT,
        $columnSessionReminderEnabled INTEGER NOT NULL DEFAULT 0,
        $columnSessionReminderAt TEXT,
        schedule_origin_id INTEGER,
        consumed_reminder_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE $exerciseTableName (
        $columnExId INTEGER PRIMARY KEY AUTOINCREMENT,
        $columnExSessionId INTEGER NOT NULL,
        $columnExApiId TEXT,
        $columnExName TEXT NOT NULL,
        $columnExTargetMuscle TEXT,
        $columnExEquipment TEXT,
        $columnExSets INTEGER NOT NULL,
        $columnExReps INTEGER NOT NULL,
        $columnExWeight REAL NOT NULL DEFAULT 0.0,
        $columnExNotes TEXT,
        $columnExPosition INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY ($columnExSessionId) REFERENCES $sessionTableName ($columnSessionId) ON DELETE CASCADE
      )
    ''');
  }

  static Future<void> createProgressTable(DatabaseExecutor db) async {
    await db.execute(
      "CREATE TABLE IF NOT EXISTS workout_progress (session_id INTEGER PRIMARY KEY, elapsed_seconds INTEGER NOT NULL DEFAULT 0, completed_sets TEXT NOT NULL DEFAULT '{}', run_started_at TEXT, progress_status TEXT NOT NULL DEFAULT 'paused', FOREIGN KEY(session_id) REFERENCES workout_sessions(id) ON DELETE CASCADE)",
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    await onUpgrade(db, oldVersion, newVersion);
  }

  /// Migrasi database antar versi skema
  static Future<void> onUpgrade(
    DatabaseExecutor db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2 && newVersion >= 2) {
      await db.execute(
        'ALTER TABLE $tableName ADD COLUMN $columnExerciseId TEXT',
      );
    }

    if (oldVersion < 3 && newVersion >= 3) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS $sessionTableName (
          $columnSessionId INTEGER PRIMARY KEY AUTOINCREMENT,
          $columnSessionTitle TEXT NOT NULL,
          $columnSessionScheduledDate TEXT NOT NULL,
          $columnSessionStatus TEXT NOT NULL,
          $columnSessionCreatedAt TEXT NOT NULL,
          $columnSessionCompletedAt TEXT
        )
      ''');

      await db.execute('''
        CREATE TABLE IF NOT EXISTS $exerciseTableName (
          $columnExId INTEGER PRIMARY KEY AUTOINCREMENT,
          $columnExSessionId INTEGER NOT NULL,
          $columnExApiId TEXT,
          $columnExName TEXT NOT NULL,
          $columnExTargetMuscle TEXT,
          $columnExEquipment TEXT,
          $columnExSets INTEGER NOT NULL,
          $columnExReps INTEGER NOT NULL,
          $columnExWeight REAL NOT NULL DEFAULT 0.0,
          $columnExNotes TEXT,
          $columnExPosition INTEGER NOT NULL DEFAULT 0,
          FOREIGN KEY ($columnExSessionId) REFERENCES $sessionTableName ($columnSessionId) ON DELETE CASCADE
        )
      ''');

      try {
        final existing = await db.query(sessionTableName);
        if (existing.isEmpty) {
          final oldLogs = await db.query(tableName, orderBy: '$columnId ASC');
          for (final row in oldLogs) {
            final name = row[columnExerciseName] as String? ?? 'Latihan';
            final date =
                row[columnWorkoutDate] as String? ??
                DateTime.now().toIso8601String().split('T')[0];
            final sets = (row[columnSets] as num?)?.toInt() ?? 3;
            final reps = (row[columnReps] as num?)?.toInt() ?? 10;
            final weight = (row[columnWeight] as num?)?.toDouble() ?? 0.0;
            final notes = row[columnNotes] as String?;
            final exId = row[columnExerciseId] as String?;

            final sid = await db.insert(sessionTableName, {
              columnSessionTitle: 'Sesi: $name',
              columnSessionScheduledDate: date,
              columnSessionStatus: 'completed',
              columnSessionCreatedAt: DateTime.now().toIso8601String(),
              columnSessionCompletedAt: date,
            });

            await db.insert(exerciseTableName, {
              columnExSessionId: sid,
              columnExApiId: exId,
              columnExName: name,
              columnExTargetMuscle: null,
              columnExEquipment: null,
              columnExSets: sets,
              columnExReps: reps,
              columnExWeight: weight,
              columnExNotes: notes,
              columnExPosition: 0,
            });
          }
        }
      } catch (_) {}
    }
    if (oldVersion < 5 && newVersion >= 5) {
      await createProgressTable(db);
    }
    if (oldVersion == 5 && newVersion >= 6) {
      await db.execute(
        'ALTER TABLE workout_progress ADD COLUMN run_started_at TEXT',
      );
      await db.execute(
        "ALTER TABLE workout_progress ADD COLUMN progress_status TEXT NOT NULL DEFAULT 'paused'",
      );
    }
    if (oldVersion < 4 && newVersion >= 4) {
      await db.execute(
        'ALTER TABLE $sessionTableName ADD COLUMN '
        '$columnSessionReminderEnabled INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute(
        'ALTER TABLE $sessionTableName ADD COLUMN $columnSessionReminderAt TEXT',
      );
    }
    if (oldVersion < 7 && newVersion >= 7) {
      await db.execute(
        'ALTER TABLE workout_sessions ADD COLUMN schedule_origin_id INTEGER',
      );
      await db.execute(
        'ALTER TABLE workout_sessions ADD COLUMN consumed_reminder_at TEXT',
      );
      // Keep original exercise/progress IDs for legacy unfinished workouts.
      // Clone only their reusable template, never delete or reset old progress.
      await db.execute('''INSERT INTO workout_sessions
        (title, scheduled_date, status, created_at, reminder_enabled, reminder_at, schedule_origin_id)
        SELECT title, scheduled_date, 'planned', created_at, reminder_enabled, reminder_at, id
        FROM workout_sessions WHERE status = 'planned'
        AND id IN (SELECT session_id FROM workout_progress)''');
      await db.execute('''INSERT INTO workout_exercises
        (session_id, exercise_api_id, exercise_name, target_muscle, equipment, sets, reps, weight, notes, position)
        SELECT s.id, e.exercise_api_id, e.exercise_name, e.target_muscle, e.equipment,
          e.sets, e.reps, e.weight, e.notes, e.position
        FROM workout_sessions s JOIN workout_exercises e ON e.session_id = s.schedule_origin_id
        WHERE s.status = 'planned' AND s.schedule_origin_id IS NOT NULL''');
      await db.execute(
        '''UPDATE workout_sessions SET status = 'active',
        schedule_origin_id = (SELECT template.id FROM workout_sessions template
          WHERE template.schedule_origin_id = workout_sessions.id AND template.status = 'planned'),
        reminder_enabled = 0
        WHERE status = 'planned' AND id IN (SELECT session_id FROM workout_progress)''',
      );
      await db.execute(
        "UPDATE workout_sessions SET schedule_origin_id = NULL WHERE status = 'planned'",
      );
    }
  }

  // =========================================================================
  // OPERASI RELASIONAL: WORKOUT SESSIONS & WORKOUT EXERCISES (CRUD LENGKAP)
  // =========================================================================

  /// A new immutable exercise snapshot; the reusable schedule is never consumed.
  Future<WorkoutSession?> findUnfinishedSession(int scheduleId) async {
    final sessions = await getAllSessions();
    sessions.sort((a, b) => (b.id ?? 0).compareTo(a.id ?? 0));
    for (final session in sessions) {
      if (session.isActive && session.scheduleOriginId == scheduleId) {
        return session;
      }
    }
    return null;
  }

  Future<WorkoutSession> startSession(
    int scheduleId, {
    bool forceNew = false,
  }) async {
    if (!forceNew) {
      final unfinished = await findUnfinishedSession(scheduleId);
      if (unfinished != null) return unfinished;
    }
    final schedule = await getSessionById(scheduleId);
    if (schedule == null || !schedule.isPlanned) {
      throw StateError('Jadwal tidak ditemukan.');
    }
    final id = await insertSessionWithExercises(
      WorkoutSession(
        title: schedule.title,
        scheduledDate: DateTime.now().toIso8601String().split('T').first,
        createdAt: DateTime.now().toIso8601String(),
        status: 'active',
        scheduleOriginId: scheduleId,
        reminderAt: schedule.reminderAt,
        exercises: schedule.exercises,
      ),
    );
    return (await getSessionById(id))!;
  }

  Future<int> insertSessionWithExercises(WorkoutSession session) async {
    final exec = await _effectiveExecutor;
    final id = exec is Database
        ? await exec.transaction((txn) => _insertSessionTxn(txn, session))
        : await _insertSessionTxn(exec, session);
    await _syncSavedReminder(id);
    return id;
  }

  Future<int> _insertSessionTxn(
    DatabaseExecutor txn,
    WorkoutSession session,
  ) async {
    final sessionMap = Map<String, dynamic>.of(session.toMap())..remove('id');
    final sessionId = await txn.insert(
      sessionTableName,
      sessionMap,
      conflictAlgorithm: ConflictAlgorithm.abort,
    );

    for (var i = 0; i < session.exercises.length; i++) {
      final ex = session.exercises[i];
      final exMap = Map<String, dynamic>.of(ex.toMap())
        ..remove('id')
        ..['session_id'] = sessionId
        ..['position'] = i;
      await txn.insert(exerciseTableName, exMap);
    }
    return sessionId;
  }

  Future<List<WorkoutSession>> getAllSessions({String? status}) async {
    final exec = await _effectiveExecutor;
    final List<Map<String, dynamic>> sessionMaps;
    if (status != null && status.isNotEmpty) {
      sessionMaps = await exec.query(
        sessionTableName,
        where: '$columnSessionStatus = ?',
        whereArgs: [status],
        orderBy: '$columnSessionScheduledDate DESC, $columnSessionId DESC',
      );
    } else {
      sessionMaps = await exec.query(
        sessionTableName,
        orderBy: '$columnSessionScheduledDate DESC, $columnSessionId DESC',
      );
    }

    final List<WorkoutSession> results = [];
    for (final sMap in sessionMaps) {
      final sId = sMap[columnSessionId] as int;
      final exMaps = await exec.query(
        exerciseTableName,
        where: '$columnExSessionId = ?',
        whereArgs: [sId],
        orderBy: '$columnExPosition ASC, $columnExId ASC',
      );
      final exercises = exMaps.map((e) => WorkoutExercise.fromMap(e)).toList();
      results.add(WorkoutSession.fromMap(sMap, exercises: exercises));
    }
    return results;
  }

  Future<WorkoutSession?> getSessionById(int id) async {
    final exec = await _effectiveExecutor;
    final sessionMaps = await exec.query(
      sessionTableName,
      where: '$columnSessionId = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (sessionMaps.isEmpty) return null;

    final exMaps = await exec.query(
      exerciseTableName,
      where: '$columnExSessionId = ?',
      whereArgs: [id],
      orderBy: '$columnExPosition ASC, $columnExId ASC',
    );
    final exercises = exMaps.map((e) => WorkoutExercise.fromMap(e)).toList();
    return WorkoutSession.fromMap(sessionMaps.first, exercises: exercises);
  }

  Future<int> updateSessionWithExercises(WorkoutSession session) async {
    if (session.id == null) {
      throw ArgumentError(
        'Sesi latihan harus memiliki ID untuk dapat diperbarui.',
      );
    }
    final exec = await _effectiveExecutor;
    final affected = exec is Database
        ? await exec.transaction((txn) => _updateSessionTxn(txn, session))
        : await _updateSessionTxn(exec, session);
    if (affected > 0) await _syncSavedReminder(session.id!);
    return affected;
  }

  Future<int> _updateSessionTxn(
    DatabaseExecutor txn,
    WorkoutSession session,
  ) async {
    final sessionMap = Map<String, dynamic>.of(session.toMap());
    final affected = await txn.update(
      sessionTableName,
      sessionMap,
      where: '$columnSessionId = ?',
      whereArgs: [session.id],
    );

    await txn.delete(
      exerciseTableName,
      where: '$columnExSessionId = ?',
      whereArgs: [session.id],
    );

    for (var i = 0; i < session.exercises.length; i++) {
      final ex = session.exercises[i];
      final exMap = Map<String, dynamic>.of(ex.toMap())
        ..remove('id')
        ..['session_id'] = session.id
        ..['position'] = i;
      await txn.insert(exerciseTableName, exMap);
    }
    return affected;
  }

  Future<int> updateSessionStatus(
    int id,
    String status, {
    String? completedAt,
  }) async {
    final exec = await _effectiveExecutor;
    final affected = await exec.update(
      sessionTableName,
      {columnSessionStatus: status, columnSessionCompletedAt: completedAt},
      where: '$columnSessionId = ?',
      whereArgs: [id],
    );
    if (affected > 0) {
      if (status == 'completed') {
        final actual = await getSessionById(id);
        if (actual?.scheduleOriginId != null) {
          await exec.update(
            sessionTableName,
            {'consumed_reminder_at': actual!.reminderAt},
            where: 'id = ?',
            whereArgs: [actual.scheduleOriginId],
          );
          final template = await getSessionById(actual.scheduleOriginId!);
          if (template?.reminderAt == actual.reminderAt) {
            await _cancelReminder(actual.scheduleOriginId!);
          }
        }
      }
      await _syncSavedReminder(id);
    }
    return affected;
  }

  Future<int> deleteSession(int id) async {
    final exec = await _effectiveExecutor;
    final affected = exec is Database
        ? await exec.transaction((txn) => _deleteSessionTxn(txn, id))
        : await _deleteSessionTxn(exec, id);
    if (affected > 0) await _cancelReminder(id);
    return affected;
  }

  Future<int> _deleteSessionTxn(DatabaseExecutor exec, int id) async {
    await exec.delete(
      exerciseTableName,
      where: '$columnExSessionId = ?',
      whereArgs: [id],
    );
    return await exec.delete(
      sessionTableName,
      where: '$columnSessionId = ?',
      whereArgs: [id],
    );
  }

  Future<void> _syncSavedReminder(int id) async {
    final service = _injectedReminder ?? reminderService;
    if (service == null) return;
    try {
      final saved = await getSessionById(id);
      if (saved == null) return;
      if (!saved.isPlanned ||
          !saved.reminderEnabled ||
          saved.reminderConsumed) {
        await service.cancel(id);
        reminderWarning.value = null;
      } else {
        reminderWarning.value = await service.sync(
          saved,
          requestPermission: false,
        );
      }
    } catch (_) {
      reminderWarning.value =
          'Data tersimpan, tetapi pengingat belum berhasil diperbarui.';
    }
  }

  Future<void> _cancelReminder(int id) async {
    final service = _injectedReminder ?? reminderService;
    if (service == null) return;
    try {
      await service.cancel(id);
      reminderWarning.value = null;
    } catch (_) {
      reminderWarning.value =
          'Data dihapus, tetapi pengingat belum berhasil dibatalkan.';
    }
  }

  Future<int> addExerciseToSession(
    int sessionId,
    WorkoutExercise exercise,
  ) async {
    final exec = await _effectiveExecutor;
    final map = Map<String, dynamic>.of(exercise.toMap())
      ..remove('id')
      ..['session_id'] = sessionId;
    return await exec.insert(exerciseTableName, map);
  }

  Future<int> deleteExercise(int exerciseId) async {
    final exec = await _effectiveExecutor;
    return await exec.delete(
      exerciseTableName,
      where: '$columnExId = ?',
      whereArgs: [exerciseId],
    );
  }

  Future<int> updateExercise(WorkoutExercise exercise) async {
    if (exercise.id == null) {
      throw ArgumentError(
        'Gerakan latihan harus memiliki ID untuk diperbarui.',
      );
    }
    final exec = await _effectiveExecutor;
    return await exec.update(
      exerciseTableName,
      exercise.toMap(),
      where: '$columnExId = ?',
      whereArgs: [exercise.id],
    );
  }

  /// Menambahkan log latihan baru ke SQLite
  Future<int> insertWorkoutLog(LocalWorkoutLog log) async {
    final exec = await _effectiveExecutor;
    return await exec.insert(
      tableName,
      Map<String, dynamic>.of(log.toMap())..remove(columnId),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  /// Mengambil semua log latihan lokal diurutkan dari yang terbaru
  Future<List<LocalWorkoutLog>> getAllWorkoutLogs() async {
    final exec = await _effectiveExecutor;
    final List<Map<String, dynamic>> maps = await exec.query(
      tableName,
      orderBy: '$columnWorkoutDate DESC, $columnId DESC',
    );
    return maps.map((item) => LocalWorkoutLog.fromMap(item)).toList();
  }

  /// Mengambil satu log latihan berdasarkan ID dengan parameterized whereArgs
  Future<LocalWorkoutLog?> getWorkoutLogById(int id) async {
    final exec = await _effectiveExecutor;
    final List<Map<String, dynamic>> maps = await exec.query(
      tableName,
      where: '$columnId = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return LocalWorkoutLog.fromMap(maps.first);
  }

  /// Memperbarui log latihan yang ada dengan parameterized whereArgs
  Future<int> updateWorkoutLog(LocalWorkoutLog log) async {
    if (log.id == null) {
      throw ArgumentError('Cannot update a workout log without an id');
    }
    final exec = await _effectiveExecutor;
    return await exec.update(
      tableName,
      log.toMap(),
      where: '$columnId = ?',
      whereArgs: [log.id],
    );
  }

  /// Menghapus log latihan berdasarkan ID dengan parameterized whereArgs
  Future<int> deleteWorkoutLog(int id) async {
    final exec = await _effectiveExecutor;
    return await exec.delete(
      tableName,
      where: '$columnId = ?',
      whereArgs: [id],
    );
  }

  /// Menghapus seluruh log latihan lokal
  Future<int> deleteAllWorkoutLogs() async {
    final exec = await _effectiveExecutor;
    return await exec.delete(tableName);
  }

  /// Menutup koneksi database jika terbuka
  Future<void> close() async {
    if (_injectedExecutor != null) return;
    final opening = _opening;
    if (opening != null) await opening;
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }
}
