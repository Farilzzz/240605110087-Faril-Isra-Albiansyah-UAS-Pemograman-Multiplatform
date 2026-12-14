import 'dart:async';

import 'package:flutter/material.dart';

import '../../database/database_helper.dart';
import '../../model/workout_exercise.dart';
import '../../model/workout_session.dart';
import '../../service/workout_progress_service.dart';

class ActiveSessionPage extends StatefulWidget {
  const ActiveSessionPage({
    super.key,
    required this.session,
    this.databaseHelper,
    this.progressService,
  });
  final WorkoutSession session;
  final DatabaseHelper? databaseHelper;
  final WorkoutProgressService? progressService;

  @override
  State<ActiveSessionPage> createState() => _ActiveSessionPageState();
}

class _ActiveSessionPageState extends State<ActiveSessionPage>
    with WidgetsBindingObserver {
  late final DatabaseHelper _database;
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
  bool get _readOnly => widget.session.isCompleted;
  int get _total =>
      widget.session.exercises.fold(0, (sum, exercise) => sum + exercise.sets);
  int get _done {
    var result = 0;
    for (var i = 0; i < widget.session.exercises.length; i++) {
      final exercise = widget.session.exercises[i];
      result += (_sets[_key(exercise, i)] ?? {})
          .where((set) => set >= 0 && set < exercise.sets)
          .length;
    }
    return result;
  }

  @override
  void initState() {
    super.initState();
    _database = widget.databaseHelper ?? DatabaseHelper.instance;
    _service =
        widget.progressService ??
        WorkoutProgressService(databaseHelper: _database);
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final id = widget.session.id;
      if (id == null) {
        throw StateError('Sesi harus disimpan sebelum latihan dimulai.');
      }
      final progress = await _service.load(id);
      if (!mounted) return;
      _timer = WorkoutProgressTimer(
        initial: Duration(seconds: progress.elapsedSeconds),
      );
      _sets.clear();
      for (final entry in progress.completedSets.entries) {
        _sets[entry.key] = entry.value.toSet();
      }
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || !_timer.isRunning) return;
        setState(() {});
        if (_timer.elapsed.inSeconds % 5 == 0) unawaited(_save());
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
    if (_readOnly) return true;
    try {
      await _service.save(
        WorkoutProgress(
          sessionId: widget.session.id!,
          elapsedSeconds: _timer.elapsed.inSeconds,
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

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && !_loading) {
      _timer.pause();
      if (mounted) setState(() {});
      unawaited(_save());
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
    _timer.pause();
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

  Future<void> _finish() async {
    if (_busy) return;
    _timer.pause();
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
        widget.session.id!,
        'completed',
        completedAt: DateTime.now().toIso8601String(),
      );
      if (affected == 0) throw StateError('Sesi tidak ditemukan.');
      if (!mounted) return;
      setState(() {
        _allowPop = true;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop(true);
      });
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
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final elapsed = _timer.elapsed;
    final duration =
        '${elapsed.inMinutes.toString().padLeft(2, '0')}:${(elapsed.inSeconds % 60).toString().padLeft(2, '0')}';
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
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    widget.session.title,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    duration,
                    style: Theme.of(context).textTheme.displayMedium,
                    textAlign: TextAlign.center,
                  ),
                  Text(
                    _timer.isRunning
                        ? 'Waktu aktif berjalan'
                        : 'Dijeda • waktu latar belakang tidak dihitung',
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
                                if (_timer.isRunning) {
                                  _timer.pause();
                                } else {
                                  _timer.start();
                                }
                                setState(() {});
                                await _save();
                              },
                        icon: Icon(
                          _timer.isRunning ? Icons.pause : Icons.play_arrow,
                        ),
                        label: Text(
                          _timer.isRunning ? 'Jeda' : 'Mulai / Lanjutkan',
                        ),
                      ),
                    const SizedBox(height: 12),
                    Text('Set selesai: $_done / $_total'),
                    LinearProgressIndicator(
                      value: _total == 0 ? 0 : _done / _total,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Repetisi dan beban di bawah adalah target jadwal, bukan hasil aktual.',
                    ),
                    if (widget.session.exercises.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('Belum ada gerakan dalam sesi ini.'),
                      ),
                    for (var i = 0; i < widget.session.exercises.length; i++)
                      _exerciseCard(widget.session.exercises[i], i),
                    if (!_readOnly) ...[
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _busy ? null : _finish,
                        child: const Text('Selesaikan latihan'),
                      ),
                      TextButton(
                        onPressed: _busy ? null : _leave,
                        child: const Text('Simpan dan kembali'),
                      ),
                    ],
                  ],
                ],
              ),
      ),
    );
  }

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
                if (exercise.notes?.isNotEmpty == true) Text(exercise.notes!),
              ],
            ),
          ),
          for (var set = 0; set < exercise.sets; set++)
            CheckboxListTile(
              title: Text('Set ${set + 1}'),
              value: _sets[key]?.contains(set) ?? false,
              onChanged: _busy || _readOnly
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
