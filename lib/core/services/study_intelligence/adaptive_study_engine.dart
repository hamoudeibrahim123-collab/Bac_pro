import '../../../database/app_database.dart';

class AdaptiveStudyItem {
  const AdaptiveStudyItem({required this.subjectId, this.lessonId, required this.title, required this.reason, required this.minutes, required this.priority});
  final int subjectId;
  final int? lessonId;
  final String title;
  final String reason;
  final int minutes;
  final int priority;
}

class AdaptiveStudyEngine {
  static List<AdaptiveStudyItem> build({
    required List<Subject> subjects,
    required List<Lesson> lessons,
    required List<Mistake> mistakes,
    required List<StudySession> sessions,
    List<Task> tasks = const [],
    List<Review> reviews = const [],
    List<ExamPaper> exams = const [],
    required int availableMinutes,
  }) {
    final result = <AdaptiveStudyItem>[];
    final used = subjects.map((s) {
      final ls = lessons.where((l) => l.subjectId == s.id).toList();
      final mastery = ls.isEmpty ? 0 : (ls.fold<int>(0, (a, b) => a + b.mastery) / ls.length).round();
      final mins = sessions.where((x) => x.subjectId == s.id && x.isFocusSession).fold<int>(0, (a, b) => a + b.durationMinutes);
      final errs = mistakes.where((m) => m.subjectId == s.id && m.mastery < 80).length;
      final dueReviews = reviews.where((r) => r.completedAt == null && !r.scheduledAt.isAfter(DateTime.now())).where((r) {
        if (r.mistakeId == null) return false;
        final matches = mistakes.where((m) => m.id == r.mistakeId).toList();
        return matches.isNotEmpty && matches.first.subjectId == s.id;
      }).length;
      final dueTasks = tasks.where((t) => !t.completed && t.subjectId == s.id && (t.dueDate == null || !t.dueDate!.isAfter(DateTime.now()))).length;
      final examPressure = exams.where((e) => e.subjectId == s.id && e.examDate != null && e.examDate!.isAfter(DateTime.now())).fold<int>(0, (v, e) {
        final days = e.examDate!.difference(DateTime.now()).inDays + 1;
        return v + (days <= 7 ? 30 : days <= 21 ? 15 : 0);
      });
      final gap = (s.targetMastery - mastery).clamp(0, 100);
      final score = gap * 2 + errs * 8 + dueReviews * 5 + dueTasks * 4 + examPressure + (mins == 0 ? 20 : 0);
      return (s, mastery, errs, score);
    }).where((x) => x.$4 > 0).toList()..sort((a, b) => b.$4.compareTo(a.$4));
    var left = availableMinutes.clamp(5, 600);
    for (final x in used) {
      if (left <= 0) break;
      final mins = (x.$2 < 50 ? 30 : x.$2 < x.$1.targetMastery ? 20 : 15).clamp(10, left);
      final lesson = lessons.where((l) => l.subjectId == x.$1.id).toList()..sort((a, b) => a.mastery.compareTo(b.mastery));
      final title = lesson.isEmpty ? 'مراجعة ' + x.$1.name : lesson.first.title;
      result.add(AdaptiveStudyItem(
        subjectId: x.$1.id, lessonId: lesson.isEmpty ? null : lesson.first.id, title: title,
        reason: x.$3 > 0 ? 'لديك ' + x.$3.toString() + ' أخطاء غير متقنة' : 'الفجوة عن الهدف ' + (x.$1.targetMastery - x.$2).toString() + '%',
        minutes: mins, priority: result.length + 1,
      ));
      left -= mins;
    }
    return result;
  }
}
