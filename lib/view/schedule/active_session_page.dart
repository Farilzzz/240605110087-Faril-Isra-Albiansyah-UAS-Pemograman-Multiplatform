import 'dart:async';

import 'package:flutter/material.dart';

import '../../database/database_helper.dart';
import '../../model/workout_exercise.dart';
import '../../model/workout_session.dart';
import '../../service/workout_progress_service.dart';
import 'scheduled_exercise_detail_page.dart';

class ActiveSessionPage extends StatefulWidget {
  const ActiveSessionPage({
    super.key,
    required this.session,
    this.databaseHelper,
    this.progressService,
    this.embedded = false,
    this.onCompleted,
  });
  final WorkoutSession session;
  final DatabaseHelper? databaseHelper;
  final WorkoutProgressService? progressService;
  final bool embedded;
  final VoidCallback? onCompleted;

  @override
  State<ActiveSessionPage> createState() => _ActiveSessionPageState();
}

class _ActiveSessionPageState extends State<ActiveSessionPage> {
  late final DatabaseHelper _database;
  late WorkoutSession _session;
  bool get _preview => _session.isPlanned;
  late final WorkoutProgressService _service;
  WorkoutProgressTimer _timer = WorkoutProgressTimer();
  final Map<String, Set<int>> _sets = {};
  Timer? _ticker;
  bool _loading = true;
  bool _busy = false;
  bool _allowPop = false;
  bool _leaving = false;
  String? _error;

  String _key(WorkoutExercise exercise, int index) =>
      exercise.id?.toString() ?? 'position:$index';
  bool get _readOnly => _session.isCompleted;
  int get _total =>
      _session.exercises.fold(0, (sum, exercise) => sum + exercise.sets);
  int get _done {
    var result = 0;
    for (var i = 0; i < _session.exercises.length; i++) {
      final exercise = _session.exercises[i];
      result += (_sets[_key(exercise, i)] ?? {})
          .where((set) => set >= 0 && set < exercise.sets)
          .length;
    }
    return result;
  }

  @override
  void initState() {
    super.initState();
    _session = widget.session;
    _database = widget.databaseHelper ?? DatabaseHelper.instance;
    _service =
        widget.progressService ??
        WorkoutProgressService(databaseHelper: _database);

    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final id = _session.id;
      if (id == null) {
        throw StateError('Sesi harus disimpan sebelum latihan dimulai.');
      }
      if (_preview) {
        final unfinished = await _database.findUnfinishedSession(id);
        if (unfinished != null) _session = unfinished;
      }
      final progress = _preview
          ? WorkoutProgress(sessionId: id)
          : await _service.load(_session.id!);
      if (!mounted) return;
      _timer = WorkoutProgressTimer(
        initial: Duration(seconds: progress.elapsedSeconds),
        runStartedAt: _readOnly ? null : progress.runStartedAt,
      );
      _sets.clear();
      for (final entry in progress.completedSets.entries) {
        _sets[entry.key] = entry.value.toSet();
      }
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || !_timer.isRunning) return;
        setState(() {});
      });
    } catch (_) {
      if (mounted) _error = 'Progres tidak dapat dimuat. Coba lagi.';
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<bool> _save() async {
    if (_readOnly || _preview) return true;
    try {
      await _service.save(
        WorkoutProgress(
          sessionId: _session.id!,
          elapsedSeconds: _timer.accumulated.inSeconds,
          runStartedAt: _timer.runStartedAt,
          progressStatus: _timer.isRunning ? 'running' : 'paused',
          completedSets: _sets,
        ),
      );
      if (mounted) {
        setState(() {
          _error = null;
        });
      }
      return true;
    } catch (_) {
      if (mounted) {
        setState(() {
          _error =
              'Progres gagal disimpan. Tetap di halaman ini dan coba simpan lagi.';
        });
      }
      return false;
    }
  }

  Future<void> _leave() async {
    if (_leaving || _busy) return;
    if (_ticker == null) {
      _leaving = true;
      setState(() {
        _allowPop = true;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop();
      });
      return;
    }
    _leaving = true;
    setState(() {
      _busy = true;
    });
    final saved = await _save();
    if (!mounted) return;
    if (saved) {
      setState(() {
        _allowPop = true;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop(true);
      });
    } else {
      setState(() {
        _busy = false;
        _leaving = false;
      });
    }
  }

  Future<void> _startNew() async {
    if (_busy || _session.scheduleOriginId == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_readOnly ? 'Mulai latihan lagi?' : 'Sesi belum selesai'),
        content: const Text(
          'Sesi sebelumnya tetap tersimpan. Mulai sesi baru dengan checklist dan timer kosong?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Lanjutkan sesi ini'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Ya, mulai baru'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
    });
    try {
      if (!_readOnly) {
        _timer.pause();
        if (!await _save()) return;
      }
      final next = await _database.startSession(
        _session.scheduleOriginId!,
        forceNew: true,
      );
      if (!mounted) return;
      _session = next;
      _sets.clear();
      _timer = WorkoutProgressTimer()..start();
      await _save();
    } catch (_) {
      if (mounted) {
        setState(() {
          _error =
              'Sesi baru gagal dimulai. Progres sebelumnya tetap tersimpan.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _finish() async {
    if (_busy) return;
    setState(() {
      _busy = true;
    });
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Selesaikan latihan?'),
        content: Text(
          _done < _total || _total == 0
              ? 'Masih ada set yang belum dicentang atau sesi belum memiliki gerakan. Selesaikan dengan progres $_done/$_total? Set yang belum dilakukan tidak akan ditandai selesai.'
              : 'Semua $_total set telah dicentang. Simpan sesi ini sebagai selesai?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Lanjut latihan'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Ya, selesaikan'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (confirmed != true) {
      setState(() {
        _busy = false;
      });
      return;
    }
    _timer.pause();
    if (!await _save()) {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
      return;
    }
    try {
      final affected = await _database.updateSessionStatus(
        _session.id!,
        'completed',
        completedAt: DateTime.now().toIso8601String(),
      );
      if (affected == 0) throw StateError('Sesi tidak ditemukan.');
      if (!mounted) return;
      setState(() {
        _session = _session.copyWith(
          status: 'completed',
          completedAt: DateTime.now().toIso8601String(),
        );
        _busy = false;
      });
      return;
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error =
              'Sesi belum berhasil diselesaikan. Progres tetap tersimpan; coba lagi.';
        });
      }
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final elapsed = _timer.elapsed;
    final duration =
        '${elapsed.inMinutes.toString().padLeft(2, '0')}:${(elapsed.inSeconds % 60).toString().padLeft(2, '0')}';
    final content = _loading
        ? const Center(child: CircularProgressIndicator())
        : _buildContent(context, duration);
    if (widget.embedded) return content;
    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) unawaited(_leave());
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Latihan aktif'),
          leading: BackButton(onPressed: _busy ? null : _leave),
        ),
        body: content,
      ),
    );
  }

  Widget _buildContent(BuildContext context, String duration) => ListView(
    shrinkWrap: widget.embedded,
    physics: widget.embedded ? const NeverScrollableScrollPhysics() : null,
    padding: const EdgeInsets.all(20),
    children: [
      if (!widget.embedded)
        Text(_session.title, style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 16),
      Text(
        duration,
        style: Theme.of(context).textTheme.displayMedium,
        textAlign: TextAlign.center,
      ),
      Text(
        _preview
            ? 'Pratinjau jadwal • jadwal dapat digunakan berulang kali'
            : _timer.isRunning
            ? 'Waktu aktif berjalan'
            : _readOnly
            ? 'Durasi latihan tersimpan'
            : 'Dijeda • tekan lanjutkan untuk menghitung waktu',
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 16),
      if (_error != null)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Text(_error!),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () async {
                          if (_ticker == null) {
                            await _load();
                          } else {
                            await _save();
                          }
                        },
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
          ),
        ),
      if (_ticker != null) ...[
        if (!_readOnly)
          FilledButton.icon(
            onPressed: _busy
                ? null
                : () async {
                    setState(() {
                      _busy = true;
                    });
                    if (_preview) {
                      try {
                        _session = await _database.startSession(_session.id!);
                      } catch (_) {
                        if (mounted) {
                          setState(() {
                            _busy = false;
                            _error = 'Latihan gagal dimulai. Coba lagi.';
                          });
                        }
                        return;
                      }
                    }
                    if (_timer.isRunning) {
                      _timer.pause();
                    } else {
                      _timer.start();
                    }
                    setState(() {});
                    await _save();
                    if (mounted) {
                      setState(() {
                        _busy = false;
                      });
                    }
                  },
            icon: Icon(_timer.isRunning ? Icons.pause : Icons.play_arrow),
            label: Text(
              _preview
                  ? 'Mulai latihan'
                  : _timer.isRunning
                  ? 'Jeda'
                  : 'Mulai / Lanjutkan',
            ),
          ),
        if (_session.scheduleOriginId != null)
          TextButton(
            onPressed: _busy ? null : _startNew,
            child: const Text('Mulai sesi baru'),
          ),
        const SizedBox(height: 12),
        Text('Set selesai: $_done / $_total'),
        LinearProgressIndicator(value: _total == 0 ? 0 : _done / _total),
        const SizedBox(height: 12),
        const Text(
          'Repetisi dan beban di bawah adalah target jadwal, bukan hasil aktual.',
        ),
        if (_session.exercises.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Belum ada gerakan dalam sesi ini.'),
          ),
        for (var i = 0; i < _session.exercises.length; i++)
          _exerciseCard(_session.exercises[i], i),
        if (!_readOnly && !_preview) ...[
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _finish,
            child: const Text('Selesaikan latihan'),
          ),
          if (!widget.embedded)
            TextButton(
              onPressed: _busy ? null : _leave,
              child: const Text('Simpan dan kembali'),
            ),
        ],
      ],
    ],
  );

  Widget _exerciseCard(WorkoutExercise exercise, int index) {
    final key = _key(exercise, index);
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  exercise.exerciseName,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  'Target: ${exercise.sets} set × ${exercise.reps} repetisi • ${exercise.weight} kg',
                ),
                if (exercise.notes?.isNotEmpty == true)
                  Text(
                    'Catatan: ${exercise.notes}',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                TextButton.icon(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (context) => SafeArea(
                      child: SizedBox(
                        height: MediaQuery.sizeOf(context).height * .8,
                        child: ScheduledExerciseDetails(exercise: exercise),
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.info_outline),
                  label: const Text('Detail gerakan'),
                ),
              ],
            ),
          ),
          for (var set = 0; set < exercise.sets; set++)
            CheckboxListTile(
              title: Text('Set ${set + 1}'),
              value: _sets[key]?.contains(set) ?? false,
              onChanged: _busy || _readOnly || _preview
                  ? null
                  : (checked) async {
                      setState(() {
                        final values = _sets.putIfAbsent(key, () => <int>{});
                        if (checked == true) {
                          values.add(set);
                        } else {
                          values.remove(set);
                        }
                      });
                      await _save();
                    },
            ),
        ],
      ),
    );
  }
}
