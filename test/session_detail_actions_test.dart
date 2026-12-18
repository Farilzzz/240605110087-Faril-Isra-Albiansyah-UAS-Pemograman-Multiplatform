import 'package:aplikasi_gym/database/database_helper.dart';

import 'package:aplikasi_gym/view/schedule/session_detail_page.dart';
import 'package:aplikasi_gym/view/schedule/schedule_editor_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'responsive_schedule_test.dart' show FakeResponsiveScheduleDbExecutor;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> open(
    WidgetTester tester, {
    String status = 'planned',
    double scale = 1,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 480);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final executor = FakeResponsiveScheduleDbExecutor()
      ..loadSampleData(includePlanned: true, includeCompleted: false);
    executor.sessions.first['status'] = status;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            padding: const EdgeInsets.only(top: 24, bottom: 24),
          ),
          child: child!,
        ),
        home: SessionDetailPage(
          sessionId: 1,
          databaseHelper: DatabaseHelper.withExecutor(executor),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final scale in [1.0, 2.0]) {
    testWidgets('actions stay reachable on short screen at text scale $scale', (
      tester,
    ) async {
      await open(tester, scale: scale);
      final edit = find.widgetWithText(OutlinedButton, 'Edit Jadwal');
      final delete = find.widgetWithText(OutlinedButton, 'Hapus jadwal');
      expect(edit.hitTestable(), findsOneWidget);
      expect(delete.hitTestable(), findsOneWidget);
      expect(tester.getRect(delete).bottom, lessThanOrEqualTo(456));
      expect(tester.getSize(delete).height, greaterThanOrEqualTo(48));
      final list = find.byType(Scrollable).first;
      await tester.drag(list, const Offset(0, -1200));
      await tester.pumpAndSettle();
      expect(edit.hitTestable(), findsOneWidget);
      expect(delete.hitTestable(), findsOneWidget);
      final scroll = tester.state<ScrollableState>(list).position;
      scroll.jumpTo(scroll.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byType(ListView).first).bottom,
        lessThanOrEqualTo(tester.getRect(edit).top),
      );
      expect(tester.takeException(), isNull);
      await tester.tap(delete);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      await tester.tap(edit);
      await tester.pumpAndSettle();
      expect(find.byType(ScheduleEditorPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final status in ['active', 'completed']) {
    testWidgets('$status retains session deletion wording', (tester) async {
      await open(tester, status: status);
      expect(find.text('Hapus jadwal'), findsNothing);
      await tester.tap(find.text('Hapus Sesi'));
      await tester.pumpAndSettle();
      expect(find.text('Hapus Sesi Latihan?'), findsOneWidget);
      expect(
        find.textContaining('Sesi aktif dan riwayat latihan tetap tersimpan.'),
        findsNothing,
      );
    });
  }

  testWidgets(
    'planned deletion uses schedule wording and explains retained sessions',
    (tester) async {
      await open(tester);
      final delete = find.text('Hapus jadwal');
      await tester.scrollUntilVisible(
        find.byIcon(Icons.delete_outline),
        200,
        maxScrolls: 100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(delete, findsOneWidget);
      await tester.tap(delete);
      await tester.pumpAndSettle();
      expect(find.text('Hapus Jadwal Latihan?'), findsOneWidget);
      expect(
        find.textContaining('Sesi aktif dan riwayat latihan tetap tersimpan.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(find.byType(SessionDetailPage), findsOneWidget);
    },
  );
}
