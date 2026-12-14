import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../model/workout_exercise.dart';
import '../../model/exercise_api_model.dart';
import '../widgets/exercise_gif_preview.dart';

class ScheduledExerciseDetailPage extends StatelessWidget {
  final WorkoutExercise exercise;
  const ScheduledExerciseDetailPage({super.key, required this.exercise});
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Detail Gerakan')), body: ScheduledExerciseDetails(exercise: exercise));
}

class ScheduledExerciseDetails extends StatefulWidget {
  final WorkoutExercise exercise;
  const ScheduledExerciseDetails({super.key, required this.exercise});
  @override
  State<ScheduledExerciseDetails> createState() => _ScheduledExerciseDetailPageState();
}
class _ScheduledExerciseDetailPageState extends State<ScheduledExerciseDetails> {
  late Future<ExerciseApiModel?> _future;
  @override
  void initState() { super.initState(); _future = _load(); }
  Future<ExerciseApiModel?> _load() async {
    final id = widget.exercise.exerciseApiId;
    if (id == null || id.isEmpty) return null;
    final client=http.Client();
    try {
      final response=await client.get(Uri.parse('https://oss.exercisedb.dev/api/v1/exercises/${Uri.encodeComponent(id)}'),headers:{'Accept':'application/json','User-Agent':'GetFitGym-ExerciseDB/1.0'}).timeout(const Duration(seconds:15));
      if(response.statusCode!=200) throw StateError('Detail online belum tersedia (HTTP ${response.statusCode}).');
      final decoded=jsonDecode(response.body);
      final data=decoded is Map ? decoded['data'] : null;
      if(data is! Map<String,dynamic>) throw const FormatException('Respons detail latihan tidak valid.');
      final item=ExerciseApiModel.fromJson(data);
      if(item.exerciseId!=id) throw const FormatException('Identitas detail latihan tidak sesuai.');
      return item;
    } finally {client.close();}
  }
  @override
  Widget build(BuildContext context) {
    final ex=widget.exercise;
    return ListView(padding:const EdgeInsets.all(20),children:[
      Text(ex.exerciseName,style:Theme.of(context).textTheme.headlineSmall),
      Text('${ex.sets} set × ${ex.reps} repetisi · ${ex.weight == 0 ? 'Tanpa beban tambahan' : '${ex.weight} kg beban tambahan'}'),
      if(ex.targetMuscle!=null) Text('Target: ${ex.targetMuscle}'),
      if(ex.equipment!=null) Text('Alat: ${ex.equipment}'),
      if(ex.notes?.isNotEmpty==true) Text('Catatan: ${ex.notes}'),
      const SizedBox(height:20),
      FutureBuilder<ExerciseApiModel?>(future:_future,builder:(context,snapshot){
        if(snapshot.connectionState!=ConnectionState.done) return const Center(child:CircularProgressIndicator());
        if(snapshot.hasError) return Column(children:[const Text('GIF dan instruksi online belum dapat dimuat. Rincian jadwal tetap tersedia offline.'),TextButton(onPressed:(){final next=_load();setState((){_future=next;});},child:const Text('Coba Lagi'))]);
        final item=snapshot.data;
        if(item==null) return const Text('Gerakan manual: GIF dan instruksi dari API tidak tersedia. Gunakan catatan yang Anda simpan.');
        return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[ExerciseGifPreview(gifUrl:item.gifUrl),const SizedBox(height:16),Text('Instruksi',style:Theme.of(context).textTheme.titleLarge),for(var i=0;i<item.instructions.length;i++) Padding(padding:const EdgeInsets.symmetric(vertical:6),child:Text('${i+1}. ${item.instructions[i]}')),const Text('Sumber: ExerciseDB OSS')]);
      })
    ]);
  }
}
