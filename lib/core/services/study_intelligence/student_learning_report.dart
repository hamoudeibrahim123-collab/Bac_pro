import '../../../database/app_database.dart';

class StudentLearningReport {
  final int lessonCount;
  final int masteredLessons;
  final int weakLessons;
  final int openMistakes;
  final int examAttempts;
  final int examAccuracy;
  final String headline;
  final List<String> actions;

  const StudentLearningReport({
    required this.lessonCount,
    required this.masteredLessons,
    required this.weakLessons,
    required this.openMistakes,
    required this.examAttempts,
    required this.examAccuracy,
    required this.headline,
    required this.actions,
  });
}

class StudentLearningReportService {
  const StudentLearningReportService();

  StudentLearningReport build({
    required List<Lesson> lessons,
    required List<Mistake> mistakes,
    required List<ExamAttempt> attempts,
  }) {
    final mastered = lessons.where((l) => l.mastery >= 80).length;
    final weak = lessons.where((l) => l.mastery < 60).length;
    final open = mistakes.where((m) => m.mastery < 80).length;
    final finished = attempts.where((a) => a.finishedAt != null).toList();
    final accuracy = finished.isEmpty
        ? 0
        : (finished.fold<int>(0, (sum, a) => sum + (a.totalQuestions <= 0 ? 0 : ((a.correctQuestions / a.totalQuestions) * 100).round())) / finished.length)
            .round()
            .clamp(0, 100);

    final actions = <String>[];
    if (open > 0) actions.add('ابدأ بمراجعة الأخطاء المفتوحة قبل إضافة مادة جديدة.');
    if (weak > 0) actions.add('خصص جلسة تركيز لدرس ضعيف واحد على الأقل.');
    if (finished.isNotEmpty && accuracy < 70) {
      actions.add('حل مجموعة أسئلة قصيرة ثم أعد الاختبار قبل رفع الصعوبة.');
    }
    if (actions.isEmpty) actions.add('حافظ على المراجعة المتباعدة ووسّع التدريب تدريجياً.');

    final headline = accuracy >= 80 && open <= 2
        ? 'الأداء مستقر مع حاجة محدودة للمراجعة.'
        : open > 0
            ? 'أولوية المرحلة الحالية هي إغلاق الأخطاء قبل التوسع.'
            : 'هناك تقدم، والخطوة التالية هي تثبيت المهارات بالتدريب.';

    return StudentLearningReport(
      lessonCount: lessons.length,
      masteredLessons: mastered,
      weakLessons: weak,
      openMistakes: open,
      examAttempts: finished.length,
      examAccuracy: accuracy,
      headline: headline,
      actions: actions,
    );
  }
}
