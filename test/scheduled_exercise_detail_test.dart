import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aplikasi_gym/model/workout_exercise.dart';
import 'package:aplikasi_gym/view/schedule/scheduled_exercise_detail_page.dart';
void main(){
 testWidgets('manual exercise keeps local details without invented media',(tester)async{
 await tester.pumpWidget(const MaterialApp(home:ScheduledExerciseDetailPage(exercise:WorkoutExercise(exerciseName:'Squat manual',sets:3,reps:10,weight:20,notes:'Jaga posisi'))));
 await tester.pumpAndSettle();
 expect(find.text('Squat manual'),findsOneWidget);
 expect(find.textContaining('Gerakan manual:'),findsOneWidget);
 expect(find.text('Catatan: Jaga posisi'),findsOneWidget);
 });
}
