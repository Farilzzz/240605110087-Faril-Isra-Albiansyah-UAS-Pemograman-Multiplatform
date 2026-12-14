import 'package:aplikasi_gym/view/schedule/schedule_editor_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:aplikasi_gym/database/database_helper.dart';
import 'package:aplikasi_gym/model/workout_session.dart';
import 'package:aplikasi_gym/model/workout_exercise.dart';
import 'package:aplikasi_gym/view/schedule/session_detail_page.dart';

class _MemoryExecutor implements DatabaseExecutor {
  final Map<String, List<Map<String, Object?>>> rows = {};
  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    final list = rows.putIfAbsent(table, () => []);
    final id = list.length + 1;
    list.add({...values, 'id': id});
    return id;
  }

  @override
  Future<int> update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    rows[table] = [
      {...values},
    ];
    return 1;
  }

  @override
  Future<int> delete(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    rows[table] = [];
    return 1;
  }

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
  }) async => rows[table] ?? [];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

WorkoutSession _session({bool enabled = true, DateTime? reminder}) {
  final date = reminder ?? DateTime.now().add(const Duration(days: 2));
  return WorkoutSession(
    id: 1,
    title: 'Leg Day',
    scheduledDate: date.toIso8601String().split('T').first,
    createdAt: DateTime.now().toIso8601String(),
    reminderEnabled: enabled,
    reminderAt: date.toIso8601String(),
    exercises: const [
      WorkoutExercise(
        exerciseName: 'Squat',
        sets: 3,
        reps: 10,
        weight: 0,
        notes: 'Kontrol gerakan',
      ),
    ],
  );
}

Future<void> _scroll(WidgetTester tester, Finder target, double delta) =>
    tester.scrollUntilVisible(
      target,
      delta,
      scrollable: find.byType(Scrollable).first,
    );

void main() {
  setUp(() => DatabaseHelper.reminderWarning.value = null);

  testWidgets(
    'editing preserves reminder time and persists even after denial',
    (tester) async {
      final executor = _MemoryExecutor();
      final session = _session(enabled: false);
      await tester.pumpWidget(
        MaterialApp(
          initialRoute: '/edit',
          routes: {
            '/': (_) => const Scaffold(body: Text('Jadwal')),
            '/edit': (_) => ScheduleEditorPage(
              session: session,
              databaseHelper: DatabaseHelper.withExecutor(executor),
              requestReminderPermission: () async => false,
            ),
          },
        ),
      );
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      await _scroll(tester, find.text('Perbarui Jadwal Latihan'), 250);
      await tester.tap(find.text('Perbarui Jadwal Latihan'));
      await tester.pumpAndSettle();
      final row = executor.rows[DatabaseHelper.sessionTableName]!.single;
      expect(row['reminder_enabled'], 1);
      expect(
        DateTime.parse(row['reminder_at']! as String).hour,
        DateTime.parse(session.reminderAt!).hour,
      );
      expect(
        find.textContaining('Jadwal berhasil diperbarui.'),
        findsOneWidget,
      );
      expect(
        find.textContaining('pengingat tidak akan tampil.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('past reminders block save only while enabled', (tester) async {
    final executor = _MemoryExecutor();
    await tester.pumpWidget(
      MaterialApp(
        home: ScheduleEditorPage(
          session: _session(
            reminder: DateTime.now().subtract(const Duration(days: 1)),
          ),
          databaseHelper: DatabaseHelper.withExecutor(executor),
        ),
      ),
    );
    await _scroll(tester, find.text('Perbarui Jadwal Latihan'), 250);
    await tester.tap(find.text('Perbarui Jadwal Latihan'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Pilih waktu pengingat di masa depan pada tanggal pelaksanaan.',
      ),
      findsOneWidget,
    );
    expect(executor.rows, isEmpty);
    ScaffoldMessenger.of(
      tester.element(find.byType(ScheduleEditorPage)),
    ).removeCurrentSnackBar();
    await tester.pumpAndSettle();
    await _scroll(tester, find.byType(SwitchListTile), -250);
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    await _scroll(tester, find.text('Perbarui Jadwal Latihan'), 250);
    await tester.tap(find.text('Perbarui Jadwal Latihan'));
    await tester.pumpAndSettle();
    expect(
      executor
          .rows[DatabaseHelper.sessionTableName]!
          .single['reminder_enabled'],
      0,
    );
    expect(
      executor.rows[DatabaseHelper.sessionTableName]!.single['reminder_at'],
      isNull,
    );
  });

  testWidgets(
    'detail shows local reminder date time and semantic notes color',
    (tester) async {
      final executor = _MemoryExecutor();
      final session = _session();
      executor.rows[DatabaseHelper.sessionTableName] = [session.toMap()];
      executor.rows[DatabaseHelper.exerciseTableName] = [
        session.exercises.single.toMap(),
      ];
      final theme = ThemeData.light();
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: SessionDetailPage(
            sessionId: 1,
            databaseHelper: DatabaseHelper.withExecutor(executor),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Diaktifkan pada perangkat ini'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Pengingat: ${session.scheduledDate}'),
        findsOneWidget,
      );
      await _scroll(tester, find.text('Catatan: Kontrol gerakan'), 150);
      final notes = tester.widget<Text>(find.text('Catatan: Kontrol gerakan'));
      expect(notes.style!.color, theme.colorScheme.onSurfaceVariant);
    },
  );

  testWidgets(
    'permission denial explains that schedule data can still be saved',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ScheduleEditorPage(
            requestReminderPermission: () async => false,
          ),
        ),
      );
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Jadwal dan data latihan tetap dapat disimpan'),
        findsOneWidget,
      );
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isTrue,
      );
      await _scroll(tester, find.text('Simpan Jadwal Latihan'), 250);
      await tester.tap(find.text('Simpan Jadwal Latihan'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Pilih waktu pengingat di masa depan pada tanggal pelaksanaan.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('permission exception does not leave the editor busy', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ScheduleEditorPage(
          requestReminderPermission: () async =>
              throw StateError('unavailable'),
        ),
      ),
    );
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
      isNotNull,
    );
    expect(
      find.textContaining('Izin notifikasi tidak dapat diperiksa'),
      findsOneWidget,
    );
  });
  testWidgets('new schedule has an optional reminder in the existing form', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ScheduleEditorPage()));
    expect(find.text('Pengingat Latihan'), findsOneWidget);
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isFalse,
    );
  });
}
