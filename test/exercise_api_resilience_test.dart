import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:aplikasi_gym/service/exercise_api_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final header in [
    '120',
    'Thu, 17 Dec 2026 01:02:00 GMT',
    'invalid',
    '',
  ]) {
    test('cooldown persists and expires without auto retry: $header', () async {
      var now = DateTime.utc(2026, 12, 17, 1);
      var calls = 0;
      final client = MockClient((_) async {
        calls++;
        return calls == 1
            ? http.Response(
                'error code: 1027',
                429,
                headers: {'retry-after': header},
              )
            : http.Response('{"success":true,"data":[]}', 200);
      });
      final first = ExerciseApiService(client: client, now: () => now);
      await expectLater(first.fetchExercises(), throwsA(isA<ApiException>()));
      final delay = header == '120' || header.startsWith('Thu') ? 120 : 60;
      expect(first.retryAt, now.add(Duration(seconds: delay)));
      final reopened = ExerciseApiService(client: client, now: () => now);
      await expectLater(
        reopened.fetchExercises(),
        throwsA(isA<ApiException>()),
      );
      expect(calls, 1);
      now = now.add(Duration(seconds: delay));
      expect((await reopened.fetchExercises()).isStale, isFalse);
      expect(calls, 2);
      reopened.dispose();
    });
  }

  test(
    'cache survives 429 and malformed response without saving errors',
    () async {
      var status = 200;
      var body = '{"success":true,"data":[{"exerciseId":"1","name":"real"}]}';
      var now = DateTime.utc(2026);
      final service = ExerciseApiService(
        now: () => now,
        client: MockClient((_) async => http.Response(body, status)),
      );
      addTearDown(service.dispose);
      expect((await service.fetchExercises()).isStale, isFalse);
      status = 429;
      body = 'error code: 1027';
      final cached = await service.fetchExercises();
      expect(cached.isStale, isTrue);
      expect(cached.cachedAt, now);
      expect(cached.fallbackError?.statusCode, 429);
      now = now.add(const Duration(minutes: 2));
      status = 200;
      body = '{"success":false}';
      expect((await service.fetchExercises()).exercises.single.name, 'real');
      body = 'not json';
      expect((await service.fetchExercises()).exercises.single.name, 'real');
      body = '{"success":true,"data":[]}';
      expect((await service.fetchExercises()).isStale, isFalse);
    },
  );

  test(
    'successful response persists and restores exact request offline',
    () async {
      final online = ExerciseApiService(
        client: MockClient(
          (_) async => http.Response(
            '{"success":true,"data":[{"exerciseId":"real-id","name":"push up"}],"meta":{"total":2,"hasNextPage":true,"nextCursor":"next"}}',
            200,
          ),
        ),
      );
      await online.fetchExercises(bodyPart: 'chest', name: 'push');
      online.dispose();
      final offline = ExerciseApiService(
        client: MockClient((_) async => throw http.ClientException('offline')),
      );
      addTearDown(offline.dispose);
      final restored = await offline.fetchExercises(
        bodyPart: 'chest',
        name: 'push',
      );
      expect(restored.exercises.single.exerciseId, 'real-id');
      expect(restored.nextCursor, 'next');
      await expectLater(
        offline.fetchExercises(bodyPart: 'back', name: 'push'),
        throwsA(isA<ApiException>()),
      );
      await expectLater(
        offline.fetchExercises(bodyPart: 'chest', name: 'curl'),
        throwsA(isA<ApiException>()),
      );
      await expectLater(
        offline.fetchExercises(bodyPart: 'chest', name: 'push', cursor: 'next'),
        throwsA(isA<ApiException>()),
      );
      await expectLater(
        offline.fetchExercises(bodyPart: 'chest', name: 'push', limit: 25),
        throwsA(isA<ApiException>()),
      );
      await expectLater(
        offline.fetchExercises(
          bodyPart: 'chest',
          name: 'push',
          targetMuscle: 'biceps',
        ),
        throwsA(isA<ApiException>()),
      );
    },
  );

  test(
    '429 Cloudflare 1027 explains upstream quota and blocks repeat calls',
    () async {
      var calls = 0;
      final service = ExerciseApiService(
        client: MockClient((_) async {
          calls++;
          return http.Response(
            'error code: 1027',
            429,
            headers: {'retry-after': '120'},
          );
        }),
      );
      addTearDown(service.dispose);
      final quota = isA<ApiException>()
          .having((e) => e.statusCode, 'status', 429)
          .having((e) => e.message, 'explanation', contains('kuota'));
      await expectLater(service.fetchExercises(), throwsA(quota));
      await expectLater(
        service.fetchExercises(bodyPart: 'chest'),
        throwsA(quota),
      );
      expect(calls, 1);
    },
  );
}
