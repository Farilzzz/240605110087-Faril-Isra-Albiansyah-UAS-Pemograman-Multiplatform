import 'package:flutter/material.dart';
import '../../database/database_helper.dart';
import '../../model/workout_session.dart';
import '../../service/exercise_api_service.dart';
import 'schedule_editor_page.dart';
import 'active_session_page.dart';
import '../../service/workout_progress_service.dart';
import '../../service/workout_notification_service.dart';

/// Halaman detail untuk melihat seluruh gerakan latihan di dalam satu sesi jadwal / riwayat.
class SessionDetailPage extends StatefulWidget {
  final int sessionId;
  final DatabaseHelper? databaseHelper;
  final ExerciseApiService? apiService;
  final WorkoutProgressService? progressService;

  const SessionDetailPage({
    super.key,
    required this.sessionId,
    this.databaseHelper,
    this.apiService,
    this.progressService,
  });

  @override
  State<SessionDetailPage> createState() => _SessionDetailPageState();
}

class _SessionDetailPageState extends State<SessionDetailPage> {
  late final DatabaseHelper _db;
  late Future<WorkoutSession?> _sessionFuture;

  @override
  void initState() {
    super.initState();
    _db = widget.databaseHelper ?? DatabaseHelper.instance;
    _loadSession();
  }

  void _loadSession() {
    setState(() {
      _sessionFuture = _db.getSessionById(widget.sessionId);
    });
  }

  bool _deleting = false;

  Future<void> _deleteSession(WorkoutSession session) async {
    if (_deleting) return;
    _deleting = true;
    try {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: Text(
            session.isPlanned ? 'Hapus Jadwal Latihan?' : 'Hapus Sesi Latihan?',
          ),
          content: Text(
            session.isPlanned
                ? 'Jadwal "${session.title}" dan daftar gerakannya akan dihapus permanen dari perangkat. Sesi aktif dan riwayat latihan tetap tersimpan.'
                : 'Sesi "${session.title}" dan seluruh gerakan di dalamnya akan dihapus permanen dari perangkat.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Hapus', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );

      if (confirm == true && mounted) {
        await _db.deleteSession(session.id!);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                session.isPlanned
                    ? 'Jadwal latihan berhasil dihapus.'
                    : 'Sesi latihan berhasil dihapus.',
              ),
              backgroundColor: Colors.redAccent,
            ),
          );
          Navigator.of(context).pop(true);
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              session.isPlanned
                  ? 'Gagal menghapus jadwal. Data tetap tersimpan; coba lagi.'
                  : 'Gagal menghapus sesi. Data tetap tersimpan; coba lagi.',
            ),
          ),
        );
      }
    } finally {
      _deleting = false;
    }
  }

  Future<void> _editSession(WorkoutSession session) async {
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ScheduleEditorPage(
          session: session,
          databaseHelper: _db,
          apiService: widget.apiService,
        ),
      ),
    );
    if (updated == true && mounted) {
      _loadSession();
    }
  }

  String _reminderLabel(WorkoutSession session) {
    if (!session.reminderEnabled) return 'Pengingat: Nonaktif';
    final date = DateTime.tryParse(session.reminderAt ?? '')?.toLocal();
    if (date == null) return 'Pengingat: Waktu belum diatur';
    final time = TimeOfDay.fromDateTime(date).format(context);
    final day =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final status = session.isCompleted
        ? 'Tidak aktif — sesi selesai'
        : date.isAfter(DateTime.now())
        ? 'Konfigurasi aktif — sedang memeriksa Android'
        : 'Waktu sudah lewat';
    return 'Pengingat: $day • $time\n$status. Pengiriman mengikuti izin dan pengaturan sistem.';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accentColor = theme.colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Workout'),
        actions: [
          IconButton(
            tooltip: 'Segarkan',
            icon: const Icon(Icons.refresh),
            onPressed: _loadSession,
          ),
        ],
      ),
      body: FutureBuilder<WorkoutSession?>(
        future: _sessionFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Text('Gagal memuat detail sesi: ${snapshot.error}'),
            );
          }

          final session = snapshot.data;
          if (session == null) {
            return const Center(child: Text('Sesi latihan tidak ditemukan.'));
          }

          final content = ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Header Card
              Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            child: Text(
                              session.title,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Chip(
                            label: Text(
                              session.statusLabel,
                              style: TextStyle(
                                color: session.isCompleted
                                    ? Theme.of(context).colorScheme.tertiary
                                    : accentColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                            backgroundColor:
                                (session.isCompleted
                                        ? Colors.green
                                        : accentColor)
                                    .withValues(alpha: 0.15),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Icon(Icons.event, size: 16, color: Colors.grey),
                          const SizedBox(width: 6),
                          Text(
                            'Tanggal: ${session.scheduledDate}',
                            style: const TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _reminderLabel(session),
                        style: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      FutureBuilder<String>(
                        future: WorkoutNotificationService.instance
                            .inspectStatus(session),
                        builder: (context, state) => Text(
                          state.data ??
                              'Memeriksa izin dan daftar pending Android…',
                          style: TextStyle(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      ValueListenableBuilder<String?>(
                        valueListenable: DatabaseHelper.reminderWarning,
                        builder: (context, warning, _) =>
                            warning == null || !session.reminderEnabled
                            ? const SizedBox.shrink()
                            : Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  warning,
                                  style: TextStyle(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                      ),
                      if (session.completedAt != null) ...[
                        const SizedBox(height: 4),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const Icon(
                              Icons.check_circle,
                              size: 16,
                              color: Colors.green,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Diselesaikan: ${session.completedAt!.split("T")[0]}',
                              style: const TextStyle(
                                color: Colors.grey,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),
                      Text(
                        'Total Gerakan: ${session.exercises.length} latihan',
                        style: TextStyle(
                          color: accentColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              ActiveSessionPage(
                key: ValueKey(
                  '${session.id}:${session.status}:${session.exercises.hashCode}',
                ),
                session: session,
                databaseHelper: _db,
                progressService: widget.progressService,
                embedded: true,
                onCompleted: _loadSession,
              ),
              const SizedBox(height: 10),
            ],
          );
          return Column(
            children: [
              Expanded(child: content),
              SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final stacked =
                        constraints.maxWidth < 360 ||
                        MediaQuery.textScalerOf(context).scale(14) > 18;
                    final actions = [
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48),
                        ),
                        onPressed: session.isPlanned
                            ? () => _editSession(session)
                            : null,
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit Jadwal'),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48),
                          foregroundColor: Colors.redAccent,
                        ),
                        onPressed: () => _deleteSession(session),
                        icon: const Icon(Icons.delete_outline),
                        label: Text(
                          session.isPlanned ? 'Hapus jadwal' : 'Hapus Sesi',
                        ),
                      ),
                    ];
                    if (stacked) {
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: actions,
                      );
                    }
                    return Row(
                      spacing: 10,
                      children: actions
                          .map((action) => Expanded(child: action))
                          .toList(),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
