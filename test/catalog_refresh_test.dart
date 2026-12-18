import 'dart:async';

import 'package:aplikasi_gym/model/exercise_api_model.dart';
import 'package:aplikasi_gym/service/exercise_api_service.dart';
import 'package:aplikasi_gym/view/workout/list_all_exercise_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class CatalogRequest {
  CatalogRequest(this.cursor, this.bodyPart, this.target, this.name);
  final String? cursor;
  final String? bodyPart;
  final String? target;
  final String? name;
  final result = Completer<ExerciseApiResponse>();
}

class CatalogService extends ExerciseApiService {
  final requests = <CatalogRequest>[];

  @override
  Future<ExerciseApiResponse> fetchExercises({
    int limit = 20,
    String? cursor,
    String? after,
    String? bodyPart,
    String? bodyParts,
    String? targetMuscle,
    String? targetMuscles,
    String? name,
  }) {
    final request = CatalogRequest(
      after ?? cursor,
      bodyPart,
      targetMuscle,
      name,
    );
    requests.add(request);
    return request.result.future;
  }
}

ExerciseApiModel exercise(String id, String name) => ExerciseApiModel(
  exerciseId: id,
  name: name,
  bodyParts: const ['chest'],
  targetMuscles: const ['pectorals'],
  equipments: const ['body weight'],
  gifUrl: '',
  instructions: const [],
  secondaryMuscles: const [],
);

ExerciseApiResponse page(List<ExerciseApiModel> items, {String? next}) =>
    ExerciseApiResponse(
      exercises: items,
      total: items.length,
      hasNextPage: next != null,
      nextCursor: next,
    );

void main() {
  testWidgets(
    'cached catalog is explicitly stale and cooldown disables retry',
    (tester) async {
      final service = CatalogService();
      addTearDown(service.dispose);
      await tester.pumpWidget(
        MaterialApp(home: ListAllExercisePage(apiService: service)),
      );
      service.requests.single.result.complete(
        ExerciseApiResponse(
          exercises: [exercise('1', 'push up')],
          total: 1,
          hasNextPage: false,
          cachedAt: DateTime(2026, 1, 1),
          fallbackError: ApiException(
            'Kuota upstream',
            statusCode: 429,
            retryAt: DateTime.now().add(const Duration(seconds: 5)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Cache / offline'), findsOneWidget);
      expect(find.text('Push Up'), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.refresh))
            .onPressed,
        isNull,
      );
      await tester.pump(const Duration(seconds: 6));
      expect(
        tester
            .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.refresh))
            .onPressed,
        isNotNull,
      );
      expect(
        service.requests.length,
        1,
      ); // Expiry enables manual retry, never auto-fetches.
    },
  );
  testWidgets(
    'empty filtered catalog still exposes refresh progress and failure',
    (tester) async {
      final service = CatalogService();
      addTearDown(service.dispose);
      await tester.pumpWidget(
        MaterialApp(home: ListAllExercisePage(apiService: service)),
      );
      service.requests.single.result.complete(page([exercise('1', 'push up')]));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'no match');
      await tester.tap(find.byTooltip('Segarkan latihan'));
      await tester.pump();
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.refresh))
            .onPressed,
        isNull,
      );
      service.requests.last.result.completeError(
        const ApiException('Gagal refresh'),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Gagal refresh'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);
    },
  );

  testWidgets(
    'refresh resets cursor, deduplicates and preserves search and target',
    (tester) async {
      final service = CatalogService();
      addTearDown(service.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: ListAllExercisePage(
            apiService: service,
            categoryName: 'biceps',
          ),
        ),
      );
      service.requests.single.result.complete(
        page([exercise('1', 'curl')], next: 'old'),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'curl');
      await tester.tap(find.byTooltip('Segarkan latihan'));
      await tester.pump();
      expect(service.requests.last.target, 'biceps');
      expect(service.requests.last.name, 'curl');
      expect(service.requests.last.cursor, isNull);
      service.requests.last.result.complete(
        page([
          exercise('2', 'curl new'),
          exercise('2', 'curl new'),
        ], next: 'new'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Curl New'), findsOneWidget);
      await tester.ensureVisible(find.text('Muat Lebih Banyak'));
      await tester.tap(find.text('Muat Lebih Banyak'));
      await tester.pump();
      expect(service.requests.last.cursor, 'new');
      expect(service.requests.last.name, 'curl');
      expect(service.requests.last.target, 'biceps');
      service.requests.last.result.complete(
        page([exercise('2', 'curl new'), exercise('3', 'curl extra')]),
      );
      await tester.pumpAndSettle();
      expect(find.text('Curl New'), findsOneWidget);
      expect(find.text('Curl Extra'), findsOneWidget);
    },
  );

  testWidgets('refresh discards pending pagination and disposed results', (
    tester,
  ) async {
    final service = CatalogService();
    addTearDown(service.dispose);
    await tester.pumpWidget(
      MaterialApp(home: ListAllExercisePage(apiService: service)),
    );
    service.requests.single.result.complete(
      page([exercise('1', 'old')], next: 'old'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Muat Lebih Banyak'));
    await tester.pump();
    final oldPage = service.requests.last;
    await tester.tap(find.byTooltip('Segarkan latihan'));
    await tester.pump();
    service.requests.last.result.complete(
      page([exercise('2', 'fresh')], next: 'fresh'),
    );
    await tester.pumpAndSettle();
    oldPage.result.complete(page([exercise('3', 'stale')]));
    await tester.pumpAndSettle();
    expect(find.text('Stale'), findsNothing);
    expect(find.text('Fresh'), findsOneWidget);
    await tester.tap(find.text('Muat Lebih Banyak'));
    await tester.pump();
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    service.requests.last.result.completeError(
      const ApiException('late error'),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'body part change keeps query and rejects older filter responses',
    (tester) async {
      final service = CatalogService();
      addTearDown(service.dispose);
      await tester.pumpWidget(
        MaterialApp(home: ListAllExercisePage(apiService: service)),
      );
      final oldRequest = service.requests.single;
      await tester.enterText(find.byType(TextField), 'press');
      await tester.tap(find.byKey(const Key('body-part-filter')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Chest').last);
      await tester.pump();
      expect(service.requests.length, 2);
      expect(service.requests.last.bodyPart, 'chest');
      expect(service.requests.last.name, 'press');
      service.requests.last.result.complete(
        page([exercise('2', 'press fresh')]),
      );
      await tester.pumpAndSettle();
      oldRequest.result.complete(page([exercise('1', 'press stale')]));
      await tester.pumpAndSettle();
      expect(find.text('Press Fresh'), findsOneWidget);
      expect(find.text('Press Stale'), findsNothing);
    },
  );

  testWidgets(
    'refresh keeps data on failure, retries and blocks duplicate requests',
    (tester) async {
      final service = CatalogService();
      addTearDown(service.dispose);
      await tester.pumpWidget(
        MaterialApp(home: ListAllExercisePage(apiService: service)),
      );
      service.requests.single.result.complete(page([exercise('1', 'push up')]));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Segarkan latihan'));
      await tester.pump();
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      await tester.tap(find.byTooltip('Segarkan latihan'));
      await tester.pump();
      expect(service.requests.length, 2);
      service.requests.last.result.completeError(
        const ApiException('Koneksi terputus'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Push Up'), findsOneWidget);
      expect(find.textContaining('Koneksi terputus'), findsOneWidget);
      await tester.tap(find.text('Coba Lagi').first);
      await tester.pump();
      service.requests.last.result.complete(
        page([exercise('2', 'new exercise')]),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Koneksi terputus'), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.text('New Exercise'), findsOneWidget);
    },
  );

  testWidgets('catalog has discoverable refresh and Indonesian title', (
    tester,
  ) async {
    final service = CatalogService();
    addTearDown(service.dispose);
    await tester.pumpWidget(
      MaterialApp(home: ListAllExercisePage(apiService: service)),
    );
    service.requests.single.result.complete(page([exercise('1', 'push up')]));
    await tester.pumpAndSettle();
    expect(find.text('List Latihan'), findsOneWidget);
    expect(find.byTooltip('Segarkan latihan'), findsOneWidget);
    await tester.tap(find.byTooltip('Segarkan latihan'));
    await tester.pump();
    expect(service.requests.length, 2);
    expect(service.requests.last.cursor, isNull);
    expect(find.text('Push Up'), findsOneWidget);
    service.requests.last.result.complete(
      page([exercise('2', 'new exercise')]),
    );
    await tester.pumpAndSettle();
    expect(find.text('New Exercise'), findsOneWidget);
    expect(find.text('Push Up'), findsNothing);
  });
}
