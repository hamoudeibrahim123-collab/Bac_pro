import 'dart:math';
import 'package:drift/drift.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../questions/questions_repository.dart';
import 'exam_paper_repository.dart';
import '../../database/app_database.dart';

class SmartExamScreen extends ConsumerStatefulWidget {
  const SmartExamScreen({super.key});
  @override ConsumerState<SmartExamScreen> createState()=>_SmartExamScreenState();
}
class _SmartExamScreenState extends ConsumerState<SmartExamScreen>{
  int count=10; List<Question> selected=[]; int current=0; int correct=0; bool started=false; final Set<int> answered={};
  Future<void> generate(List<Question> all) async {
    final items=[...all]..shuffle(Random());
    final target=items.where((q)=>q.difficulty>=2).toList();
    final pool=(target+items).toSet().toList()..shuffle(Random());
    final chosen = pool.take(count.clamp(1, pool.length)).toList();
    final repo = ref.read(examPaperRepositoryProvider);
    final paperId = await repo.add(
      ExamPapersCompanion.insert(
        year: DateTime.now().year,
        branch: 'smart',
        subjectId: const Value(null),
        session: 'adaptive',
        examType: const Value('smart'),
        title: 'امتحان ذكي',
        durationMinutes: const Value(30),
      ),
    );
    for (var i = 0; i < chosen.length; i++) {
      final q = chosen[i];
      await repo.addQuestion(
        ExamQuestionsCompanion.insert(
          paperId: paperId,
          questionNumber: i + 1,
          content: q.question,
          answer: Value(q.answer),
          rubric: Value(q.explanation),
          lessonId: Value(q.lessonId),
          difficulty: Value(q.difficulty),
        ),
      );
    }
    if (!mounted) return;
    setState(() { selected = chosen; current = 0; correct = 0; answered.clear(); started = true; });
  }
  void answer(bool ok){
    final q=selected[current];
    if(answered.contains(q.id))return;
    answered.add(q.id); if(ok)correct++;
    if(current<selected.length-1)setState(()=>current++);else _finish();
  }
  void _finish(){showDialog<void>(context:context,builder:(_)=>AlertDialog(title:const Text('نتيجة النموذج الذكي'),content:Text('النتيجة: ' + correct.toString() + ' / ' + selected.length.toString() + '\nالأسئلة بُنيت من بنك الأسئلة المحلي الفعلي.'),actions:[FilledButton(onPressed:()=>Navigator.pop(context),child:const Text('تم'))]));}
  @override Widget build(BuildContext context){
    final all=ref.watch(questionsProvider).value??const [];
    return Scaffold(appBar:AppBar(title:const Text('مولّد الامتحان الذكي')),body:ListView(padding:const EdgeInsets.all(16),children:[
      if(!started) ...[
        const Card(child:Padding(padding:EdgeInsets.all(16),child:Text('ينشئ نموذجاً من بنك الأسئلة الموجود فعلياً، ويعطي أولوية للأسئلة المتوسطة والصعبة. لا يولّد أسئلة من فراغ.'))),
        DropdownButtonFormField<int>(initialValue:count,items:[5,10,15,20].map((x)=>DropdownMenuItem(value:x,child:Text(x.toString()+' أسئلة'))).toList(),onChanged:(v)=>setState(()=>count=v??10),decoration:const InputDecoration(labelText:'حجم النموذج')),
        const SizedBox(height:12),FilledButton.icon(onPressed:all.isEmpty?null:()=>generate(all),icon:const Icon(Icons.auto_awesome),label:Text(all.isEmpty?'أضف أسئلة أولاً':'توليد النموذج')),
      ] else if(selected.isNotEmpty) ...[
        Text('السؤال '+(current+1).toString()+' من '+selected.length.toString()),
        const SizedBox(height:10),Card(child:Padding(padding:const EdgeInsets.all(18),child:Text(selected[current].question,style:Theme.of(context).textTheme.titleMedium))),
        const SizedBox(height:12),FilledButton(onPressed:()=>answer(true),child:const Text('أعرف الإجابة الصحيحة')),
        OutlinedButton(onPressed:()=>answer(false),child:const Text('أخطأت')),
        const SizedBox(height:8),Text('الصعوبة: '+selected[current].difficulty.toString()),
      ]
    ]));
  }
}
