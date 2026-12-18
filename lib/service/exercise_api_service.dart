import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:aplikasi_gym/model/exercise_api_model.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final DateTime? retryAt;

  const ApiException(this.message, {this.statusCode, this.retryAt});

  @override
  String toString() =>
      'ApiException: $message${statusCode != null ? ' (Status: $statusCode)' : ''}';
}

class ExerciseApiResponse {
  final List<ExerciseApiModel> exercises;
  final int total;
  final bool hasNextPage;
  final String? nextCursor;
  final DateTime? cachedAt;
  final ApiException? fallbackError;
  bool get isStale => cachedAt != null;

  const ExerciseApiResponse({
    required this.exercises,
    required this.total,
    required this.hasNextPage,
    this.nextCursor,
    this.cachedAt,
    this.fallbackError,
  });
}

class ExerciseApiService {
  static const String baseUrl = 'https://oss.exercisedb.dev/api/v1';
  static const Duration defaultTimeout = Duration(seconds: 15);

  final http.Client _client;
  final Duration timeout;
  final DateTime Function() _now;
  DateTime? _retryAt;
  static const _cooldownKey = 'exercisedb.cooldown.v1';
  static const _cachePrefix = 'exercisedb.catalog.v1:';

  Future<void> _saveCache(
    SharedPreferences? prefs,
    Uri uri,
    String body,
  ) async {
    if (prefs == null || body.length > 250000) return;
    try {
      final saved = await prefs.setString(
        '$_cachePrefix$uri',
        jsonEncode({'savedAt': _now().toIso8601String(), 'body': body}),
      );
      if (!saved) return;
      // Bound this optional public catalog cache; never touch workout keys.
      final keys = prefs
          .getKeys()
          .where((k) => k.startsWith(_cachePrefix))
          .toList();
      keys.sort(
        (a, b) =>
            (prefs.getString(a) ?? '').compareTo(prefs.getString(b) ?? ''),
      );
      for (final key in keys.take(keys.length > 20 ? keys.length - 20 : 0)) {
        await prefs.remove(key);
      }
    } catch (_) {
      /* An optional cache failure is not a network failure. */
    }
  }

  ExerciseApiResponse? _readCache(
    SharedPreferences? prefs,
    Uri uri,
    ApiException error,
  ) {
    try {
      final raw = prefs?.getString('$_cachePrefix$uri');
      if (raw == null) return null;
      final entry = jsonDecode(raw) as Map<String, dynamic>;
      final savedAt = DateTime.parse(entry['savedAt'] as String);
      final page = _handleResponse(http.Response(entry['body'] as String, 200));
      return ExerciseApiResponse(
        exercises: page.exercises,
        total: page.total,
        hasNextPage: page.hasNextPage,
        nextCursor: page.nextCursor,
        cachedAt: savedAt,
        fallbackError: error,
      );
    } catch (_) {
      return null;
    }
  }

  DateTime? get retryAt => _retryAt;

  ApiException _quotaError() => ApiException(
    'ExerciseDB sedang membatasi permintaan / kuota layanan upstream (HTTP 429). '
    'Bukan kesalahan jadwal Anda. Coba manual setelah '
    '${_retryAt?.toLocal()}. Waktu pulih layanan belum dapat dipastikan.',
    statusCode: 429,
    retryAt: _retryAt,
  );

  Future<SharedPreferences?> _preferences() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null; // Optional cache must not prevent an online request.
    }
  }

  ExerciseApiService({
    http.Client? client,
    this.timeout = defaultTimeout,
    DateTime Function()? now,
  }) : _client = client ?? http.Client(),
       _now = now ?? DateTime.now;

  Future<ExerciseApiResponse> fetchExercises({
    int limit = 20,
    String? cursor,
    String? after,
    String? bodyPart,
    String? bodyParts,
    String? targetMuscle,
    String? targetMuscles,
    String? name,
  }) async {
    final queryParams = <String, String>{
      'limit': limit.clamp(1, 25).toString(),
    };

    final effectiveCursor = after ?? cursor;
    if (effectiveCursor != null && effectiveCursor.isNotEmpty) {
      queryParams['after'] = effectiveCursor;
    }

    final effectiveBodyPart = bodyParts ?? bodyPart;
    if (effectiveBodyPart != null &&
        effectiveBodyPart.isNotEmpty &&
        effectiveBodyPart.toLowerCase() != 'all exercise' &&
        effectiveBodyPart.toLowerCase() != 'all exercises' &&
        effectiveBodyPart.toLowerCase() != 'all') {
      queryParams['bodyParts'] = effectiveBodyPart.toLowerCase();
    }

    final effectiveTargetMuscle = targetMuscles ?? targetMuscle;
    if (effectiveTargetMuscle != null && effectiveTargetMuscle.isNotEmpty) {
      queryParams['targetMuscles'] = effectiveTargetMuscle.toLowerCase();
    }

    if (name != null && name.trim().isNotEmpty) {
      queryParams['name'] = name.trim();
    }

    final uri = Uri.parse(
      '$baseUrl/exercises',
    ).replace(queryParameters: queryParams);

    final preferences = await _preferences();
    final storedRetry = DateTime.tryParse(
      preferences?.getString(_cooldownKey) ?? '',
    );
    if (storedRetry != null &&
        (_retryAt == null || storedRetry.isAfter(_retryAt!))) {
      _retryAt = storedRetry;
    }
    try {
      try {
        if (_retryAt != null && _now().isBefore(_retryAt!)) throw _quotaError();
        final response = await _client
            .get(
              uri,
              headers: {
                'Accept': 'application/json',
                'User-Agent': 'GetFitGym-ExerciseDB/1.0',
              },
            )
            .timeout(timeout);

        if (response.statusCode == 429) {
          final header = response.headers['retry-after'];
          final seconds = int.tryParse(header ?? '');
          DateTime? until;
          if (seconds != null && seconds >= 0) {
            until = _now().add(Duration(seconds: seconds));
          } else if (header != null) {
            try {
              until = HttpDate.parse(header);
            } catch (_) {
              /* Invalid header. */
            }
          }
          _retryAt = until != null && until.isAfter(_now())
              ? until
              : _now().add(const Duration(minutes: 1));
          try {
            await preferences?.setString(
              _cooldownKey,
              _retryAt!.toIso8601String(),
            );
          } catch (_) {
            /* Keep in-memory cooldown if storage is unavailable. */
          }
          throw _quotaError();
        }
        final page = _handleResponse(response);
        await _saveCache(preferences, uri, response.body);
        return page;
      } on SocketException catch (e) {
        throw ApiException(
          'Tidak dapat terhubung ke server ExerciseDB. Periksa koneksi internet Anda. ($e)',
        );
      } on TimeoutException {
        throw const ApiException(
          'Permintaan data ke ExerciseDB melebihi batas waktu (timeout). Silakan coba lagi.',
        );
      } on http.ClientException catch (e) {
        throw ApiException(
          'Tidak dapat terhubung ke server ExerciseDB: ${e.message}',
        );
      } on FormatException catch (e) {
        throw ApiException(
          'Gagal mengolah format data respons dari server. ($e)',
        );
      } catch (e) {
        if (e is ApiException) rethrow;
        throw ApiException('Terjadi kendala saat memuat data latihan: $e');
      }
    } on ApiException catch (error) {
      final cached = _readCache(preferences, uri, error);
      if (cached != null) return cached;
      rethrow;
    }
  }

  ExerciseApiResponse _handleResponse(http.Response response) {
    final statusCode = response.statusCode;

    if (statusCode < 200 || statusCode >= 300) {
      throw ApiException(
        'Server ExerciseDB merespons kesalahan ($statusCode).',
        statusCode: statusCode,
      );
    }

    dynamic decoded;
    try {
      decoded = json.decode(response.body);
    } catch (e) {
      throw ApiException('Format data JSON dari server tidak valid: $e');
    }

    if (decoded is! Map<String, dynamic>) {
      throw const ApiException(
        'Format data JSON dari server tidak sesuai standar.',
      );
    }

    final success = decoded['success'] as bool? ?? false;
    if (!success) {
      throw ApiException(
        'Server ExerciseDB merespons status gagal.',
        statusCode: statusCode,
      );
    }

    final dataList = decoded['data'];
    if (dataList is! List) {
      throw const ApiException(
        'Struktur atribut data latihan tidak berbentuk list.',
      );
    }

    final exercises = dataList
        .whereType<Map<String, dynamic>>()
        .map((item) => ExerciseApiModel.fromJson(item))
        .toList();

    int total = exercises.length;
    bool hasNextPage = false;
    String? nextCursor;

    final meta = decoded['meta'];
    if (meta is Map<String, dynamic>) {
      total = meta['total'] as int? ?? total;
      hasNextPage = meta['hasNextPage'] as bool? ?? false;
      nextCursor = meta['nextCursor'] as String?;
    }

    return ExerciseApiResponse(
      exercises: exercises,
      total: total,
      hasNextPage: hasNextPage,
      nextCursor: nextCursor,
    );
  }

  void dispose() {
    _client.close();
  }

  void close() {
    dispose();
  }
}
