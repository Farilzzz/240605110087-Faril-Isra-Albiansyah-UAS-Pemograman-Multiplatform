import 'package:aplikasi_gym/database/database_helper.dart';
import 'package:aplikasi_gym/view/schedule/schedule_history_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'responsive_schedule_test.dart' show FakeResponsiveScheduleDbExecutor;

class DeleteExecutor extends FakeResponsiveScheduleDbExecutor {
  bool failDelete = false;

  @override
  Future<int> delete(String table, {String? where, List<Object?>? whereArgs}) {
    if (failDelete) throw StateError('Simulated deletion failure');
    return super.delete(table, where: where, whereArgs: whereArgs);
  }
}

void main() {
  for (final status in ['planned', 'active', 'completed']) {
    for (final outcome in ['cancel', 'success', 'failure']) {
      testWidgets('$status list trash uses correct wording on $outcome', (
        tester,
      ) async {
        final executor = DeleteExecutor()
          ..loadSampleData(includePlanned: true, includeCompleted: false);
        executor.sessions.first['status'] = status;
        executor.sessions.first['title'] = 'Push Day';
        executor.exercises.clear();
        executor.failDelete = outcome == 'failure';
        final planned = status == 'planned';
        await tester.pumpWidget(
          MaterialApp(
            home: ScheduleHistoryPage(
              databaseHelper: DatabaseHelper.withExecutor(executor),
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (status == 'completed') {
          await tester.tap(find.text('Riwayat Latihan'));
          await tester.pumpAndSettle();
        }
        final trash = find.byIcon(Icons.delete_outline).hitTestable();
        expect(trash, findsOneWidget);
        await tester.tap(trash);
        await tester.pumpAndSettle();
        expect(
          find.text(planned ? 'Hapus Jadwal Latihan?' : 'Hapus Sesi Latihan?'),
          findsOneWidget,
        );
        expect(
          find.text(
            planned
                ? 'Jadwal "Push Day" dan daftar gerakannya akan dihapus permanen dari perangkat. Sesi aktif dan riwayat latihan tetap tersimpan.'
                : 'Sesi "Push Day" beserta seluruh gerakannya akan dihapus permanen dari perangkat.',
          ),
          findsOneWidget,
        );
        expect(
          find.byTooltip(planned ? 'Hapus jadwal' : 'Hapus sesi'),
          findsOneWidget,
        );
        await tester.tap(find.text(outcome == 'cancel' ? 'Batal' : 'Hapus'));
        await tester.pumpAndSettle();
        expect(
          executor.sessions,
          outcome == 'success' ? isEmpty : hasLength(1),
        );
        if (outcome != 'cancel') {
          final noun = planned ? 'jadwal' : 'sesi';
          expect(
            find.text(
              outcome == 'failure'
                  ? 'Gagal menghapus $noun. Data tetap tersimpan; coba lagi.'
                  : '${planned ? 'Jadwal' : 'Sesi'} latihan berhasil dihapus.',
            ),
            findsOneWidget,
          );
        }
        expect(tester.takeException(), isNull);
      });
    }
  }
}
