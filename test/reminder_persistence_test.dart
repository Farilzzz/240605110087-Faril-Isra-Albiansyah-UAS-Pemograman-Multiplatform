import 'package:aplikasi_gym/database/database_helper.dart';
import 'package:aplikasi_gym/model/workout_session.dart';
import 'package:aplikasi_gym/service/workout_reminder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';

import 'database_migration_test.dart' show MigrationRecordingDb;
import 'workout_relational_database_test.dart'
    show MockRelationalDatabaseExecutor;

class RecordingReminder implements WorkoutReminder {
  RecordingReminder(this.db);
  final MockRelationalDatabaseExecutor db;
  final List<WorkoutSession> synced = [];
  final List<int> cancelled = [];
  bool fail = false;
  String? warning;
  void Function(int)? onCancel;

  @override
  Future<String?> sync(
    WorkoutSession session, {
    bool requestPermission = false,
  }) async {
    expect(requestPermission, isFalse);
    expect(db.sessions.single['id'], session.id);
    expect(db.sessions.single['reminder_at'], session.reminderAt);
    synced.add(session);
    if (fail) throw StateError('Device unavailable');
    return warning;
  }

  @override
  Future<void> cancel(int id) async {
    onCancel?.call(id);
    cancelled.add(id);
    if (fail) throw StateError('Device unavailable');
  }
}

class FailingDatabase extends MockRelationalDatabaseExecutor {
  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    throw StateError('Write failed');
  }
}

WorkoutSession session() => WorkoutSession.fromInput(
  title: 'Reminder workout',
  scheduledDate: '2027-01-15',
  reminderEnabled: true,
  reminderAt: '2027-01-15T17:30:00.000',
);

void main() {
  late MockRelationalDatabaseExecutor db;
  late RecordingReminder reminder;
  late DatabaseHelper helper;

  setUp(() {
    DatabaseHelper.reminderService = null;
    DatabaseHelper.reminderWarning.value = null;
    db = MockRelationalDatabaseExecutor();
    reminder = RecordingReminder(db);
    helper = DatabaseHelper.withExecutor(db, reminderService: reminder);
  });
  tearDown(() {
    DatabaseHelper.reminderService = null;
    DatabaseHelper.reminderWarning.value = null;
  });

  test('legacy model defaults off, round-trip and explicit nullable copy', () {
    final legacy = WorkoutSession.fromMap({'id': 9, 'title': 'Legacy'});
    expect(legacy.reminderEnabled, isFalse);
    expect(legacy.reminderAt, isNull);
    final enabled = WorkoutSession.fromMap(session().toMap());
    expect(enabled.reminderEnabled, isTrue);
    expect(enabled.reminderAt, '2027-01-15T17:30:00.000');
    expect(enabled.copyWith(title: 'Edited').reminderAt, enabled.reminderAt);
    final cleared = enabled.copyWith(reminderEnabled: false, reminderAt: null);
    expect(cleared.reminderAt, isNull);
    expect(cleared.toMap()['reminder_enabled'], 0);
  });

  test('v3 to v4 adds only columns and preserves existing tables', () async {
    final migration = MigrationRecordingDb();
    final legacyRows = <Map<String, Object?>>[
      {'id': 4, 'title': 'Keep me', 'status': 'completed'},
    ];
    migration.tables[DatabaseHelper.sessionTableName] = legacyRows;
    await DatabaseHelper.onUpgrade(migration, 3, 4);
    expect(migration.executedStatements, [
      'ALTER TABLE workout_sessions ADD COLUMN reminder_enabled INTEGER NOT NULL DEFAULT 0',
      'ALTER TABLE workout_sessions ADD COLUMN reminder_at TEXT',
    ]);
    expect(migration.tables[DatabaseHelper.sessionTableName], same(legacyRows));
    migration.executedStatements.clear();
    await DatabaseHelper.onUpgrade(migration, 4, 4);
    expect(migration.executedStatements, isEmpty);
  });

  test(
    'insert reloads persisted reminder and updates reuse the same ID',
    () async {
      final id = await helper.insertSessionWithExercises(session());
      final loaded = await helper.getSessionById(id);
      expect(loaded!.reminderEnabled, isTrue);
      expect(loaded.reminderAt, session().reminderAt);
      expect(reminder.synced.single.id, id);
      await helper.updateSessionWithExercises(
        loaded.copyWith(
          title: 'Moved workout',
          reminderAt: '2027-01-16T18:00:00.000',
        ),
      );
      expect(db.sessions, hasLength(1));
      expect(reminder.synced.map((s) => s.id), [id, id]);
      expect(reminder.synced.last.title, 'Moved workout');
      expect(
        (await helper.getSessionById(id))!.reminderAt,
        '2027-01-16T18:00:00.000',
      );
    },
  );

  test(
    'completion cancels after saved status and reopening syncs saved state',
    () async {
      final id = await helper.insertSessionWithExercises(session());
      reminder.onCancel = (_) =>
          expect(db.sessions.single['status'], 'completed');
      await helper.updateSessionStatus(
        id,
        'completed',
        completedAt: '2027-01-15',
      );
      expect(reminder.cancelled, [id]);
      await helper.updateSessionStatus(id, 'planned');
      expect(reminder.synced, hasLength(2));
      expect(reminder.synced.last.status, 'planned');
    },
  );

  test(
    'disable cancels and delete cancels only after parent deletion',
    () async {
      final id = await helper.insertSessionWithExercises(session());
      await helper.updateSessionWithExercises(
        (await helper.getSessionById(
          id,
        ))!.copyWith(reminderEnabled: false, reminderAt: null),
      );
      expect(reminder.cancelled, [id]);
      reminder.onCancel = (_) => expect(db.sessions, isEmpty);
      await helper.deleteSession(id);
      expect(reminder.cancelled, [id, id]);
    },
  );

  test(
    'device sync errors and warnings do not invalidate saved data',
    () async {
      reminder.fail = true;
      final id = await helper.insertSessionWithExercises(session());
      expect(await helper.getSessionById(id), isNotNull);
      expect(DatabaseHelper.reminderWarning.value, isNotNull);
      reminder.fail = false;
      reminder.warning = 'Permission denied';
      await helper.updateSessionStatus(id, 'planned');
      expect(DatabaseHelper.reminderWarning.value, 'Permission denied');
      reminder.warning = null;
      await helper.updateSessionStatus(id, 'planned');
      expect(DatabaseHelper.reminderWarning.value, isNull);
    },
  );

  test('cancellation errors do not invalidate deletion', () async {
    final id = await helper.insertSessionWithExercises(session());
    reminder.fail = true;
    expect(await helper.deleteSession(id), 1);
    expect(await helper.getSessionById(id), isNull);
    expect(DatabaseHelper.reminderWarning.value, isNotNull);
  });

  test('failed persistence never invokes device synchronization', () async {
    final broken = DatabaseHelper.withExecutor(
      FailingDatabase(),
      reminderService: reminder,
    );
    await expectLater(
      broken.insertSessionWithExercises(session()),
      throwsStateError,
    );
    expect(reminder.synced, isEmpty);
    expect(reminder.cancelled, isEmpty);
  });

  test(
    'static startup service is resolved by helpers created before startup',
    () async {
      final defaultHelper = DatabaseHelper.withExecutor(db);
      DatabaseHelper.reminderService = reminder;
      await defaultHelper.insertSessionWithExercises(session());
      expect(reminder.synced, hasLength(1));
    },
  );
}
