import 'package:aplikasi_gym/database/database_helper.dart';
import 'package:aplikasi_gym/model/workout_session.dart';
import 'package:aplikasi_gym/view/schedule/schedule_history_page.dart';
import 'package:aplikasi_gym/view/schedule/session_detail_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'workout_relational_database_test.dart'
    show MockRelationalDatabaseExecutor;

void main() {
  testWidgets(
    'all unfinished snapshots without a template are reachable only in Jadwal',
    (tester) async {
      final db = DatabaseHelper.withExecutor(MockRelationalDatabaseExecutor());
      final activeIds = <int>[];
      // Both preserved attempts refer to a schedule that no longer exists.
      for (final title in ['Percobaan lama', 'Percobaan baru']) {
        activeIds.add(
          await db.insertSessionWithExercises(
            WorkoutSession(
              title: title,
              scheduleOriginId: 999,
              scheduledDate: '2026-12-16',
              createdAt: '2026-12-16T08:00:00',
              status: 'active',
            ),
          ),
        );
      }
      await db.insertSessionWithExercises(
        const WorkoutSession(
          title: 'Workout selesai',
          scheduledDate: '2026-12-15',
          createdAt: '2026-12-15T08:00:00',
          completedAt: '2026-12-15T09:00:00',
          status: 'completed',
        ),
      );
      expect((await db.getAllSessions()).where((s) => s.isPlanned), isEmpty);
      await tester.pumpWidget(
        MaterialApp(home: ScheduleHistoryPage(databaseHelper: db)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Workout belum selesai'), findsOneWidget);
      expect(find.text('Workout selesai'), findsNothing);
      expect(find.byTooltip('Edit jadwal'), findsNothing);
      final titles = ['Percobaan lama', 'Percobaan baru'];
      for (var index = 0; index < titles.length; index++) {
        final title = find.text(titles[index]);
        await tester.scrollUntilVisible(
          title,
          160,
          scrollable: find.byType(Scrollable).first,
        );
        final card = find.ancestor(of: title, matching: find.byType(Card));
        expect(
          find.descendant(of: card, matching: find.text('Sedang latihan')),
          findsOneWidget,
        );
        expect(find.byTooltip('Edit jadwal'), findsNothing);
        await tester.tap(title);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<SessionDetailPage>(find.byType(SessionDetailPage))
              .sessionId,
          activeIds[index],
        );
        await tester.pageBack();
        await tester.pumpAndSettle();
      }

      await tester.tap(find.text('Riwayat Latihan'));
      await tester.pumpAndSettle();
      expect(find.text('Workout selesai'), findsOneWidget);
      expect(find.text('Workout belum selesai'), findsNothing);
      expect(find.text('Percobaan lama'), findsNothing);
      expect(find.text('Percobaan baru'), findsNothing);
      expect(find.text('Sedang latihan'), findsNothing);
      expect(find.text('Selesai'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
