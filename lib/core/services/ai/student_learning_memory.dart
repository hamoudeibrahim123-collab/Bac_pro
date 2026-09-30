import 'package:shared_preferences/shared_preferences.dart';
import '../../../database/app_database.dart';

class StudentLearningMemory {
  static const _lastUpdatedKey = 'learning_memory_updated_at';

  static Future<void> save({
    required List<Lesson> lessons,
    required List<Mistake> mistakes,
    required List<ExamAttempt> attempts,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final weak = lessons.where((l) => l.mastery < 60).length;
    final mastered = lessons.where((l) => l.mastery >= 80).length;
    final openMistakes = mistakes.where((m) => m.mastery < 80).length;
    final answered = attempts.fold<int>(0, (s, a) => s + a.answeredQuestions);
    final correct = attempts.fold<int>(0, (s, a) => s + a.correctQuestions);
    await prefs.setStringList('learning_memory_state', [
      'الدروس: ' + lessons.length.toString(),
      'الدروس الضعيفة: ' + weak.toString(),
      'الدروس المتقنة: ' + mastered.toString(),
      'الأخطاء المفتوحة: ' + openMistakes.toString(),
      'دقة الامتحانات: ' + (answered == 0 ? '0' : (correct / answered * 100).round().toString()) + '%',
    ]);
    await prefs.setString(_lastUpdatedKey, DateTime.now().toIso8601String());
  }

  static Future<String> context() async {
    final prefs = await SharedPreferences.getInstance();
    final state = prefs.getStringList('learning_memory_state') ?? const <String>[];
    if (state.isEmpty) return 'لا توجد ذاكرة تعليمية كافية بعد.';
    return 'حالة الطالب التعليمية الحالية (تستخدم للتخصيص التعليمي فقط):\n' + state.join('\n');
  }
}