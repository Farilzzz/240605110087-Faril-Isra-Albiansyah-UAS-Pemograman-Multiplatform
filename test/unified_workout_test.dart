import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aplikasi_gym/database/database_helper.dart';
import 'package:aplikasi_gym/model/workout_session.dart';
import 'package:aplikasi_gym/view/schedule/session_detail_page.dart';
import 'package:aplikasi_gym/view/schedule/active_session_page.dart';
import 'package:aplikasi_gym/view/schedule/scheduled_exercise_detail_page.dart';
import 'package:aplikasi_gym/service/workout_progress_service.dart';
import 'workout_progress_test.dart' show ProgressExecutor, session;

class DetailDatabase extends DatabaseHelper {
  DetailDatabase(this.value) : super.withExecutor(ProgressExecutor());
  WorkoutSession value;
  @override
  Future<WorkoutSession?> getSessionById(int id) async => value;
  @override
  Future<int> updateSessionStatus(
    int id,
    String status, {
    String? completedAt,
  }) async {
    value = value.copyWith(status: status, completedAt: completedAt);
    return 1;
  }
}

class PushCounter extends NavigatorObserver {
  int pushes = 0;
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushes++;
  }
}

void main() {
  testWidgets('finish confirms once and reloads readonly history inline', (
    tester,
  ) async {
    final executor = ProgressExecutor();
    final db = DetailDatabase(session);
    final observer = PushCounter();
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [observer],
        home: SessionDetailPage(
          sessionId: 9,
          databaseHelper: db,
          progressService: WorkoutProgressService(executor: executor),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, -700));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Selesaikan latihan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, selesaikan'));
    await tester.pumpAndSettle();
    expect(db.value.isCompleted, isTrue);
    expect(executor.row!['progress_status'], 'paused');
    expect(executor.row!['run_started_at'], isNull);
    expect(find.byType(SessionDetailPage), findsOneWidget);
    expect(find.byType(ActiveSessionPage), findsOneWidget);
    expect(find.text('Selesaikan latihan'), findsNothing);
    expect(observer.pushes, 2); // Initial page and confirmation dialog only.
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('route exit and reopen preserve a running segment', (
    tester,
  ) async {
    final executor = ProgressExecutor();
    final db = DetailDatabase(session);
    final service = WorkoutProgressService(executor: executor);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SessionDetailPage(
                  sessionId: 9,
                  databaseHelper: db,
                  progressService: service,
                ),
              ),
            ),
            child: const Text('Open workout'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open workout'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Mulai / Lanjutkan'));
    await tester.tap(find.text('Mulai / Lanjutkan'));
    await tester.pumpAndSettle();
    final started = executor.row!['run_started_at'];
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(executor.row!['progress_status'], 'running');
    expect(executor.row!['run_started_at'], started);
    await tester.tap(find.text('Open workout'));
    await tester.pumpAndSettle();
    expect(find.text('Jeda'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('workout runs inline and details open in a sheet', (
    tester,
  ) async {
    final executor = ProgressExecutor();
    final observer = PushCounter();
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [observer],
        home: SessionDetailPage(
          sessionId: 9,
          databaseHelper: DetailDatabase(session),
          progressService: WorkoutProgressService(executor: executor),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ActiveSessionPage), findsOneWidget);
    expect(find.byType(Scaffold), findsOneWidget);
    expect(find.text('Tandai Selesai (Simpan ke Riwayat)'), findsNothing);
    await tester.ensureVisible(find.text('Mulai / Lanjutkan'));
    await tester.tap(find.text('Mulai / Lanjutkan'));
    await tester.pumpAndSettle();
    expect(observer.pushes, 1);
    expect(executor.row!['progress_status'], 'running');
    await tester.ensureVisible(find.text('Detail gerakan'));
    await tester.tap(find.text('Detail gerakan'));
    await tester.pumpAndSettle();
    expect(find.byType(ScheduledExerciseDetails), findsOneWidget);
    expect(find.byType(ScheduledExerciseDetailPage), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'completed workout displays readonly progress without reopen shortcut',
    (tester) async {
      final executor = ProgressExecutor()
        ..row = {
          'session_id': 9,
          'elapsed_seconds': 95,
          'completed_sets': '{"3":[0]}',
          'progress_status': 'paused',
          'run_started_at': null,
        };
      await tester.pumpWidget(
        MaterialApp(
          home: SessionDetailPage(
            sessionId: 9,
            databaseHelper: DetailDatabase(
              session.copyWith(status: 'completed'),
            ),
            progressService: WorkoutProgressService(executor: executor),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('01:35'), findsOneWidget);
      await tester.ensureVisible(find.byType(CheckboxListTile).first);
      expect(
        tester
            .widget<CheckboxListTile>(find.byType(CheckboxListTile).first)
            .onChanged,
        isNull,
      );
      expect(find.text('Kembalikan ke Jadwal Aktif'), findsNothing);
      expect(find.text('Selesaikan latihan'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
