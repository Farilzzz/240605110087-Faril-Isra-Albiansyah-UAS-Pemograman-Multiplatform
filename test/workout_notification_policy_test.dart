import 'package:flutter_test/flutter_test.dart';
import 'package:aplikasi_gym/model/workout_session.dart';
import 'package:aplikasi_gym/service/workout_notification_service.dart';

void main() {
  test('payload accepts only stable positive session IDs', () {
    expect(WorkoutNotificationService.parsePayload('workout:42'), 42);
    for (final p in [
      'workout:0',
      'workout:-1',
      'workout:bad',
      'wrong:1',
      'workout:2147483648',
    ]) {
      expect(WorkoutNotificationService.parsePayload(p), isNull);
    }
  });
  test('past disabled and completed reminders never reschedule', () {
    final now = DateTime(2030, 1, 1, 10);
    final s = WorkoutSession(
      id: 1,
      title: 'Upper Body',
      scheduledDate: '2030-01-01',
      createdAt: now.toIso8601String(),
      reminderEnabled: true,
      reminderAt: now.add(const Duration(minutes: 5)).toIso8601String(),
    );
    expect(
      WorkoutNotificationService.reminderDate(s, now),
      now.add(const Duration(minutes: 5)),
    );
    expect(
      WorkoutNotificationService.reminderDate(
        s.copyWith(status: 'completed'),
        now,
      ),
      isNull,
    );
    expect(
      WorkoutNotificationService.reminderDate(
        s.copyWith(reminderEnabled: false),
        now,
      ),
      isNull,
    );
    expect(
      WorkoutNotificationService.reminderDate(
        s,
        now.add(const Duration(hours: 1)),
      ),
      isNull,
    );
  });
}
