import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:aplikasi_gym/view/schedule/active_session_page.dart';
import 'package:aplikasi_gym/view/schedule/session_detail_page.dart';
import 'package:aplikasi_gym/view/schedule/schedule_history_page.dart';
import 'package:aplikasi_gym/service/workout_notification_service.dart';
import 'package:aplikasi_gym/service/workout_progress_service.dart';
import 'workout_progress_test.dart' show ProgressExecutor;
import 'package:aplikasi_gym/database/database_helper.dart';
import 'package:aplikasi_gym/model/workout_session.dart';
import 'package:aplikasi_gym/model/workout_exercise.dart';
import 'workout_relational_database_test.dart'
    show MockRelationalDatabaseExecutor;

class MigrationExecutor extends MockRelationalDatabaseExecutor {
  final List<String> statements = [];
  @override
  Future<void> execute(String sql, [List<Object?>? arguments]) async {
    statements.add(sql);
  }
}

class FailingDeleteDatabase extends DatabaseHelper {
  FailingDeleteDatabase()
    : super.withExecutor(MockRelationalDatabaseExecutor());
  @override
  Future<List<WorkoutSession>> getAllSessions({String? status}) async => const [
    WorkoutSession(
      id: 1,
      title: 'Push',
      scheduledDate: '2026-12-16',
      createdAt: '2026-12-16',
    ),
  ];
  @override
  Future<int> deleteSession(int id) async => throw StateError('disk full');
}

void main() {
  testWidgets('delete failure keeps list and shows recoverable error', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ScheduleHistoryPage(databaseHelper: FailingDeleteDatabase()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Hapus jadwal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Gagal menghapus'), findsOneWidget);
    expect(find.text('Push'), findsOneWidget);
  });
  test(
    'consumed reminder stays suppressed until its configured time changes',
    () {
      const schedule = WorkoutSession(
        title: 'Push',
        scheduledDate: '2026-12-16',
        createdAt: '2026-12-16',
        reminderEnabled: true,
        reminderAt: '2030-01-01T08:00:00',
        consumedReminderAt: '2030-01-01T08:00:00',
      );
      expect(
        WorkoutNotificationService.reminderDate(schedule, DateTime(2026)),
        isNull,
      );
      expect(
        WorkoutNotificationService.reminderDate(
          schedule.copyWith(reminderAt: '2030-01-02T08:00:00'),
          DateTime(2026),
        ),
        isNotNull,
      );
    },
  );
  testWidgets('actual session snapshot cannot be edited as a schedule', (
    tester,
  ) async {
    final db = DatabaseHelper.withExecutor(MockRelationalDatabaseExecutor());
    final id = await db.insertSessionWithExercises(
      const WorkoutSession(
        title: 'Push',
        scheduledDate: '2026-12-16',
        createdAt: '2026-12-16',
      ),
    );
    final actual = await db.startSession(id);
    await tester.pumpWidget(
      MaterialApp(
        home: SessionDetailPage(
          sessionId: actual.id!,
          databaseHelper: db,
          progressService: WorkoutProgressService(executor: ProgressExecutor()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Edit Jadwal'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Edit Jadwal'),
          )
          .onPressed,
      isNull,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });
  test(
    'version seven upgrade adds linkage without deleting historical progress',
    () async {
      final db = MigrationExecutor();
      await DatabaseHelper.onUpgrade(db, 6, 7);
      expect(
        db.statements.take(2).every((sql) => sql.startsWith('ALTER TABLE')),
        isTrue,
      );
      expect(
        db.statements.any(
          (sql) => sql.contains('INSERT INTO workout_sessions'),
        ),
        isTrue,
      );
      expect(
        db.statements.any(
          (sql) => sql.contains('DELETE') || sql.contains('DROP'),
        ),
        isFalse,
      );
    },
  );
  testWidgets(
    'schedule previews movements without writing progress before start',
    (tester) async {
      final db = DatabaseHelper.withExecutor(MockRelationalDatabaseExecutor());
      final id = await db.insertSessionWithExercises(
        const WorkoutSession(
          title: 'Kaki',
          scheduledDate: '2026-12-16',
          createdAt: '2026-12-16',
          exercises: [
            WorkoutExercise(exerciseName: 'Squat', sets: 2, reps: 10),
          ],
        ),
      );
      final progress = ProgressExecutor();
      await tester.pumpWidget(
        MaterialApp(
          home: ActiveSessionPage(
            session: (await db.getSessionById(id))!,
            databaseHelper: db,
            progressService: WorkoutProgressService(executor: progress),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Squat'), findsOneWidget);
      expect(find.text('Mulai latihan'), findsOneWidget);
      expect(find.text('Selesaikan latihan'), findsNothing);
      expect(find.textContaining('Pratinjau jadwal'), findsOneWidget);
      expect(
        tester
            .widget<CheckboxListTile>(find.byType(CheckboxListTile).first)
            .onChanged,
        isNull,
      );
      expect(progress.writes, 0);
      await tester.tap(find.text('Mulai latihan'));
      await tester.pumpAndSettle();
      expect(find.text('Jeda'), findsOneWidget);
      expect(find.text('Mulai sesi baru'), findsOneWidget);
      await tester.tap(find.text('Mulai sesi baru'));
      await tester.pumpAndSettle();
      expect(find.text('Sesi belum selesai'), findsOneWidget);
      await tester.tap(find.text('Lanjutkan sesi ini'));
      await tester.pumpAndSettle();
      expect(progress.row!['session_id'], isNot(id));
      expect((await db.getSessionById(id))!.isPlanned, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  test(
    'unfinished snapshot resumes unless a new session is explicitly confirmed',
    () async {
      final db = DatabaseHelper.withExecutor(MockRelationalDatabaseExecutor());
      final id = await db.insertSessionWithExercises(
        const WorkoutSession(
          title: 'Push',
          scheduledDate: '2026-12-16',
          createdAt: '2026-12-16',
        ),
      );
      final first = await db.startSession(id);
      final resumed = await db.startSession(id);
      expect(resumed.id, first.id);
      final newer = await db.startSession(id, forceNew: true);
      expect(newer.id, isNot(first.id));
      expect((await db.startSession(id)).id, newer.id);
      expect((await db.getSessionById(first.id!))!.isActive, isTrue);
    },
  );
  test(
    'starting and completing twice keeps reusable schedule and unique snapshots',
    () async {
      final executor = MockRelationalDatabaseExecutor();
      final db = DatabaseHelper.withExecutor(executor);
      final scheduleId = await db.insertSessionWithExercises(
        const WorkoutSession(
          title: 'Kaki',
          scheduledDate: '2026-12-16',
          createdAt: '2026-12-16',
          reminderEnabled: true,
          reminderAt: '2026-12-17T08:00:00',
          exercises: [
            WorkoutExercise(exerciseName: 'Squat', sets: 3, reps: 10),
          ],
        ),
      );
      // Dynamic call keeps RED a missing-behavior failure rather than compile error.
      final WorkoutSession first = await (db as dynamic).startSession(
        scheduleId,
      );
      expect(first.id, isNot(scheduleId));
      expect(first.status, 'active');
      expect(first.toMap()['schedule_origin_id'], scheduleId);
      expect(
        first.exercises.single.id,
        isNot((await db.getSessionById(scheduleId))!.exercises.single.id),
      );
      expect(first.reminderEnabled, isFalse);
      final original = (await db.getSessionById(scheduleId))!;
      await db.updateSessionWithExercises(
        original.copyWith(
          title: 'Kaki diubah',
          exercises: const [
            WorkoutExercise(exerciseName: 'Lunge', sets: 4, reps: 8),
          ],
        ),
      );
      expect(
        (await db.getSessionById(first.id!))!.exercises.single.exerciseName,
        'Squat',
      );
      await db.updateSessionStatus(
        first.id!,
        'completed',
        completedAt: '2026-12-16T09:00:00',
      );
      final WorkoutSession second = await (db as dynamic).startSession(
        scheduleId,
      );
      expect(second.id, isNot(first.id));
      expect((await db.getSessionById(first.id!))!.isCompleted, isTrue);
      final template = (await db.getSessionById(scheduleId))!;
      expect(template.isPlanned, isTrue);
      expect(template.reminderEnabled, isTrue);
      expect(template.toMap()['consumed_reminder_at'], template.reminderAt);
      expect(template.reminderAt, '2026-12-17T08:00:00');
      await db.updateSessionWithExercises(
        template.copyWith(reminderAt: '2026-12-18T08:00:00'),
      );
      await db.updateSessionStatus(second.id!, 'completed');
      final edited = (await db.getSessionById(scheduleId))!;
      expect(edited.reminderConsumed, isFalse);
    },
  );
}
