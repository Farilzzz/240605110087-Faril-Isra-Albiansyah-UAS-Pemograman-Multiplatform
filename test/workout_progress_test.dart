import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:aplikasi_gym/database/database_helper.dart';
import 'package:aplikasi_gym/model/workout_session.dart';
import 'package:aplikasi_gym/model/workout_exercise.dart';
import 'package:aplikasi_gym/view/schedule/active_session_page.dart';
import 'package:aplikasi_gym/service/workout_progress_service.dart';

class ProgressExecutor implements DatabaseExecutor {
  Map<String, Object?>? row;
  bool fail = false;
  int writes = 0;
  @override
  Future<List<Map<String, Object?>>> query(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
  }) async => row == null ? [] : [row!];
  @override
  Future<int> rawInsert(String sql, [List<Object?>? arguments]) async {
    if (fail) throw StateError('disk full');
    writes++;
    row = {
      'session_id': arguments![0],
      'elapsed_seconds': arguments[1],
      'completed_sets': arguments[2],
      'run_started_at': arguments[3],
      'progress_status': arguments[4],
    };
    return 1;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const session = WorkoutSession(
  id: 9,
  status: 'active',
  title: 'Latihan',
  scheduledDate: '2026-12-14',
  createdAt: '2026-12-14',
  exercises: [WorkoutExercise(id: 3, exerciseName: 'Squat', sets: 2, reps: 10)],
);

void main() {
  test('backward wall clock cannot subtract accumulated seconds', () {
    final started = DateTime.utc(2026, 12, 14);
    final timer = WorkoutProgressTimer(
      initial: const Duration(seconds: 12),
      runStartedAt: started,
      wallClock: () => started.subtract(const Duration(hours: 1)),
    );
    expect(timer.elapsed.inSeconds, 12);
    timer.pause();
    expect(timer.accumulated.inSeconds, 12);
    expect(timer.runStartedAt, isNull);
  });
  test('running UTC snapshot restores wall time after reopening', () async {
    final executor = ProgressExecutor();
    final started = DateTime.utc(2026, 12, 14, 10);
    await WorkoutProgressService(executor: executor).save(
      WorkoutProgress(
        sessionId: 9,
        elapsedSeconds: 65,
        runStartedAt: started,
        progressStatus: 'running',
      ),
    );
    final restored = await WorkoutProgressService(executor: executor).load(9);
    expect(restored.runStartedAt, started);
    expect(restored.progressStatus, 'running');
    final timer = WorkoutProgressTimer(
      initial: Duration(seconds: restored.elapsedSeconds),
      runStartedAt: restored.runStartedAt,
      wallClock: () => started.add(const Duration(seconds: 30)),
    );
    expect(timer.elapsed.inSeconds, 95);
    expect(timer.isRunning, isTrue);
  });
  test('snapshot reload preserves elapsed seconds and checked sets', () async {
    final executor = ProgressExecutor();
    final service = WorkoutProgressService(executor: executor);
    expect((await service.load(9)).elapsedSeconds, 0);
    await service.save(
      WorkoutProgress(
        sessionId: 9,
        elapsedSeconds: 65,
        completedSets: {
          '3': {1},
        },
      ),
    );
    final restored = await WorkoutProgressService(executor: executor).load(9);
    expect(restored.elapsedSeconds, 65);
    expect(restored.completedSets['3'], {1});
  });
  test('failed save is surfaced and a retry remains possible', () async {
    final executor = ProgressExecutor()..fail = true;
    final service = WorkoutProgressService(executor: executor);
    final progress = WorkoutProgress(sessionId: 9);
    await expectLater(service.save(progress), throwsStateError);
    executor.fail = false;
    await service.save(progress);
    expect(executor.writes, 1);
  });
  testWidgets('back remains open on failed save and retries successfully', (
    tester,
  ) async {
    final executor = ProgressExecutor();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => ActiveSessionPage(
                  session: session,
                  databaseHelper: DatabaseHelper.withExecutor(executor),
                  progressService: WorkoutProgressService(executor: executor),
                ),
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    executor.fail = true;
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.textContaining('Progres gagal disimpan'), findsOneWidget);
    executor.fail = false;
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Open'), findsOneWidget);
  });
  testWidgets(
    'background leaves persisted timer running without periodic writes',
    (tester) async {
      final executor = ProgressExecutor()
        ..row = {
          'session_id': 9,
          'elapsed_seconds': 65,
          'completed_sets': '{}',
        };
      await tester.pumpWidget(
        MaterialApp(
          home: ActiveSessionPage(
            session: session,
            progressService: WorkoutProgressService(executor: executor),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('01:05'), findsOneWidget);
      await tester.tap(find.text('Mulai / Lanjutkan'));
      await tester.pump(const Duration(seconds: 3));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      final writes = executor.writes;
      await tester.pump(const Duration(seconds: 10));
      expect(executor.writes, writes);
      expect(executor.row!['elapsed_seconds'], 65);
      expect(executor.row!['progress_status'], 'running');
      expect(
        DateTime.tryParse(executor.row!['run_started_at'] as String),
        isNotNull,
      );
      expect(find.text('Jeda'), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'active page checks sets and warns before incomplete completion',
    (tester) async {
      final executor = ProgressExecutor();
      await tester.pumpWidget(
        MaterialApp(
          home: ActiveSessionPage(
            session: session,
            databaseHelper: DatabaseHelper.withExecutor(executor),
            progressService: WorkoutProgressService(executor: executor),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('00:00'), findsOneWidget);
      await tester.tap(find.byType(CheckboxListTile).first);
      await tester.pumpAndSettle();
      expect(executor.row!['completed_sets'], '{"3":[0]}');
      await tester.scrollUntilVisible(find.text('Selesaikan latihan'), 200);
      await tester.tap(find.text('Selesaikan latihan'));
      await tester.pumpAndSettle();
      expect(find.textContaining('belum dicentang'), findsOneWidget);
      await tester.tap(find.text('Lanjut latihan'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  test(
    'timer excludes paused time and resumes accumulated active duration',
    () {
      var now = Duration.zero;
      final timer = WorkoutProgressTimer(clock: () => now);
      timer.start();
      now = const Duration(seconds: 12);
      timer.pause();
      now = const Duration(seconds: 80);
      expect(timer.elapsed.inSeconds, 12);
      timer.start();
      now = const Duration(seconds: 85);
      expect(timer.elapsed.inSeconds, 17);
      timer.pause();
      expect(timer.isRunning, isFalse);
    },
  );
}
