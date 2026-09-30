import '../../../features/exams/exam_engine_service.dart';

class AdaptiveExamGenerationService {
  const AdaptiveExamGenerationService();

  ExamBlueprint blueprint({
    required int questionCount,
    required int priorityQuestions,
    int? availableMinutes,
  }) {
    return ExamEngineService.buildBlueprint(
      totalQuestions: questionCount,
      priorityCount: priorityQuestions,
      availableMinutes: availableMinutes,
    );
  }

  String generationPrompt({
    required String curriculumContext,
    required ExamBlueprint plan,
  }) {
    return '''
أنشئ امتحاناً تدريبياً اعتماداً حصراً على السياق الدراسي المرفق.
عدد الأسئلة: ${plan.totalQuestions}
أسئلة أولوية مرتبطة بنقاط الضعف: ${plan.priorityQuestions}
أسئلة متوسطة: ${plan.mediumQuestions}
أسئلة صعبة: ${plan.hardQuestions}
أسئلة سهلة: ${plan.easyQuestions}

أخرج JSON صالحاً فقط. لا تخترع معلومات خارج السياق.
السياق:
$curriculumContext
''';
  }
}
