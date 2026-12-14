import '../model/workout_session.dart';

/// Device reminder boundary. Notification IDs must equal the persisted session ID.
abstract class WorkoutReminder {
  /// Returns a user-facing warning, or null when synchronization succeeds.
  /// Persistence never requests permission implicitly.
  Future<String?> sync(
    WorkoutSession session, {
    bool requestPermission = false,
  });

  Future<void> cancel(int id);
}
