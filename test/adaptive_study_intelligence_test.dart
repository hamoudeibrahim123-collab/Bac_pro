import 'package:flutter_test/flutter_test.dart';
import 'package:bac_pro/database/app_database.dart';
import 'package:bac_pro/core/services/study_intelligence/adaptive_study_engine.dart';
import 'package:bac_pro/core/services/study_intelligence/concept_prerequisite_graph.dart';
import 'package:bac_pro/core/services/study_intelligence/study_intelligence.dart';

void main() {
  test('correct answers increase mastery and schedule a future review', () {
    final update = AdaptiveMasteryEngine.update(
      currentMastery: 40,
      correct: true,
      difficulty: 3,
      responseTimeSeconds: 30,
    );
    expect(update.mastery, greaterThan(40));
    expect(update.mastery, lessThanOrEqualTo(100));
    expect(update.nextReviewDays, greaterThanOrEqualTo(1));
  });

  test('incorrect answers reduce mastery and force near-term review', () {
    final update = AdaptiveMasteryEngine.update(
      currentMastery: 70,
      correct: false,
      difficulty: 4,
    );
    expect(update.mastery, lessThan(70));
    expect(update.nextReviewDays, 1);
  });

  test('failed recall always returns to first review interval', () {
    expect(
      SpacedReviewScheduler.nextIntervalDays(
        mastery: 90,
        consecutiveCorrect: 8,
        recalled: false,
      ),
      1,
    );
  });

  test('successful recall interval grows with mastery and streak', () {
    final short = SpacedReviewScheduler.nextIntervalDays(
      mastery: 40,
      consecutiveCorrect: 1,
      recalled: true,
    );
    final long = SpacedReviewScheduler.nextIntervalDays(
      mastery: 85,
      consecutiveCorrect: 5,
      recalled: true,
    );
    expect(long, greaterThan(short));
  });

  test('adaptive plan uses exam accuracy as a real pressure signal', () {
    final subject = Subject(
      id: 1,
      name: 'رياضيات',
      colorHex: '#3157D5',
      icon: null,
      coefficient: 5,
      targetMastery: 80,
      createdAt: DateTime(2026, 9, 1),
      updatedAt: DateTime(2026, 9, 1),
    );
    final lesson = Lesson(
      id: 1,
      subjectId: 1,
      title: 'الدوال',
      description: null,
      mastery: 75,
      estimatedMinutes: 30,
      createdAt: DateTime(2026, 9, 1),
      updatedAt: DateTime(2026, 9, 1),
    );
    final paper = ExamPaper(
      id: 1,
      year: 2026,
      branch: 'scientific',
      subjectId: 1,
      session: 'first',
      examType: 'official',
      title: 'اختبار',
      questionDocumentId: null,
      solutionDocumentId: null,
      markingRubricDocumentId: null,
      sourceUrl: null,
      durationMinutes: 60,
      examDate: DateTime(2026, 9, 30),
      createdAt: DateTime(2026, 9, 1),
    );
    final attempt = ExamAttempt(
      id: 1,
      paperId: 1,
      title: 'اختبار',
      totalQuestions: 10,
      answeredQuestions: 10,
      correctQuestions: 2,
      durationSeconds: 1800,
      startedAt: DateTime(2026, 9, 20),
      finishedAt: DateTime(2026, 9, 20, 0, 30),
    );
    final plan = AdaptiveStudyEngine.build(
      subjects: [subject],
      lessons: [lesson],
      mistakes: const [],
      sessions: const [],
      exams: [paper],
      examAttempts: [attempt],
      availableMinutes: 30,
      now: DateTime(2026, 9, 24),
    );
    expect(plan, isNotEmpty);
    expect(plan.single.subjectId, 1);
    expect(plan.single.minutes, 30);
    expect(plan.single.reason, contains('دقة الاختبارات'));
    expect(plan.single.action, AdaptiveStudyAction.practiceQuestions);
  });

  test('lesson-level planning targets the lesson with its own mistakes and tasks', () {
    final subject = Subject(
      id: 21,
      name: 'رياضيات',
      colorHex: '#3157D5',
      icon: null,
      coefficient: 5,
      targetMastery: 80,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );
    Lesson makeLesson(int id, String title, int mastery) => Lesson(
          id: id,
          subjectId: 21,
          title: title,
          description: null,
          mastery: mastery,
          estimatedMinutes: 20,
          createdAt: DateTime(2026, 1, 1),
          updatedAt: DateTime(2026, 1, 1),
        );
    final lessons = [
      makeLesson(210, 'الدوال', 75),
      makeLesson(211, 'المتتاليات', 75),
    ];
    final mistakes = [
      Mistake(
        id: 1,
        questionId: null,
        subjectId: 21,
        lessonId: 211,
        category: 'understanding',
        note: null,
        repetitions: 2,
        mastery: 20,
        nextReviewAt: DateTime(2026, 9, 1),
        createdAt: DateTime(2026, 8, 1),
        updatedAt: DateTime(2026, 8, 1),
      ),
    ];
    final tasks = [
      Task(
        id: 1,
        title: 'إصلاح أخطاء المتتاليات',
        description: null,
        subjectId: 21,
        lessonId: 211,
        dueDate: DateTime(2026, 9, 1),
        priority: 4,
        estimatedMinutes: 20,
        completed: false,
        completedAt: null,
        createdAt: DateTime(2026, 8, 1),
        updatedAt: DateTime(2026, 8, 1),
      ),
    ];

    final plan = AdaptiveStudyEngine.build(
      subjects: [subject],
      lessons: lessons,
      mistakes: mistakes,
      sessions: const [],
      tasks: tasks,
      availableMinutes: 30,
      now: DateTime(2026, 9, 2),
    );

    expect(plan, isNotEmpty);
    expect(plan.first.lessonId, 211);
    expect(plan.first.title, 'المتتاليات');
    expect(plan.first.action, AdaptiveStudyAction.spacedReview);
  });

  test('diagnostic level steers weak subject toward foundation study', () {
    final subject = Subject(
      id: 9,
      name: 'كيمياء',
      colorHex: '#3157D5',
      icon: null,
      coefficient: 4,
      targetMastery: 80,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );
    final lesson = Lesson(
      id: 9,
      subjectId: 9,
      title: 'الأساسيات',
      description: null,
      mastery: 70,
      estimatedMinutes: 30,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );

    final plan = AdaptiveStudyEngine.build(
      subjects: [subject],
      lessons: [lesson],
      mistakes: const [],
      sessions: const [],
      diagnosticScores: const {9: 35},
      availableMinutes: 30,
      now: DateTime(2026, 9, 1),
    );

    expect(plan, isNotEmpty);
    expect(plan.single.minutes, 30);
    expect(plan.single.action, AdaptiveStudyAction.focusLesson);
    expect(plan.single.reason, contains('35/100'));
  });

  test('adaptive planning emphasizes the latest five exam attempts', () {
    final subject = Subject(
      id: 7,
      name: 'فيزياء',
      colorHex: '#3157D5',
      icon: null,
      coefficient: 4,
      targetMastery: 80,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );
    final lesson = Lesson(
      id: 7,
      subjectId: 7,
      title: 'الحركة',
      description: null,
      mastery: 75,
      estimatedMinutes: 30,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );
    final paper = ExamPaper(
      id: 7,
      year: 2026,
      branch: 'scientific',
      subjectId: 7,
      session: 'first',
      examType: 'official',
      title: 'فيزياء',
      questionDocumentId: null,
      solutionDocumentId: null,
      markingRubricDocumentId: null,
      sourceUrl: null,
      durationMinutes: 60,
      examDate: DateTime(2027, 1, 1),
      createdAt: DateTime(2026, 1, 1),
    );
    final attempts = List<ExamAttempt>.generate(
      11,
      (index) => ExamAttempt(
        id: index + 1,
        paperId: 7,
        title: 'فيزياء',
        totalQuestions: 10,
        answeredQuestions: 10,
        correctQuestions: index >= 6 ? 10 : 0,
        durationSeconds: 1200,
        startedAt: DateTime(2026, 8, 1).add(Duration(days: index)),
        finishedAt: DateTime(2026, 8, 1).add(
          Duration(days: index, minutes: 20),
        ),
      ),
    );
    final plan = AdaptiveStudyEngine.build(
      subjects: [subject],
      lessons: [lesson],
      mistakes: const [],
      sessions: const [],
      exams: [paper],
      examAttempts: attempts,
      availableMinutes: 30,
      now: DateTime(2026, 9, 1),
    );
    expect(plan, isNotEmpty);
    expect(plan.single.minutes, 30);
    expect(plan.single.action, AdaptiveStudyAction.focusLesson);
  });
  test('planner prioritizes a missing foundation before its dependent lesson', () {
    final subject = Subject(id: 41, name: 'رياضيات', colorHex: '#3157D5', icon: null, coefficient: 5, targetMastery: 80, createdAt: DateTime(2026, 1, 1), updatedAt: DateTime(2026, 1, 1));
    Lesson makeLesson(int id, String title, int mastery) => Lesson(id: id, subjectId: 41, title: title, description: null, mastery: mastery, estimatedMinutes: 20, createdAt: DateTime(2026, 1, 1), updatedAt: DateTime(2026, 1, 1));
    final plan = AdaptiveStudyEngine.build(subjects: [subject], lessons: [makeLesson(410, 'الأساسيات', 35), makeLesson(411, 'التطبيقات', 90)], mistakes: const [], sessions: const [], lessonPrerequisites: const {411: [410]}, availableMinutes: 40, now: DateTime(2026, 9, 1));
    expect(plan, isNotEmpty);
    expect(plan.first.lessonId, 410);
    expect(plan.firstWhere((item) => item.lessonId == 411).action, AdaptiveStudyAction.focusLesson);
    final advanced = plan.firstWhere((item) => item.lessonId == 411);
    expect(advanced.reason, contains('المتطلبات السابقة'));
    expect(advanced.unmetPrerequisiteLessonIds, contains(410));
  });

  test('cross-subject prerequisite is rejected and never considered ready', () {
    final graph = ConceptPrerequisiteGraph([
      const ConceptNode(
        id: 'a',
        title: 'Lesson A',
        mastery: 100,
        scopeId: 'math',
      ),
      const ConceptNode(
        id: 'b',
        title: 'Lesson B',
        mastery: 100,
        scopeId: 'physics',
        prerequisiteIds: ['a'],
      ),
    ]);
    expect(
      graph.validate().any(
        (issue) => issue.type == ConceptGraphIssueType.crossScopePrerequisite,
      ),
      isTrue,
    );
    final status = graph.statusFor('b');
    expect(status.isReady, isFalse);
    expect(status.hasInvalidRelationship, isTrue);
    expect(status.unmetConceptIds, contains('a'));
  });

  test('planner excludes a lesson with a cross-subject prerequisite edge', () {
    Subject makeSubject(int id, String name) => Subject(
          id: id,
          name: name,
          colorHex: '#3157D5',
          icon: null,
          coefficient: 4,
          targetMastery: 80,
          createdAt: DateTime(2026, 1, 1),
          updatedAt: DateTime(2026, 1, 1),
        );
    Lesson makeLesson(int id, int subjectId, String title) => Lesson(
          id: id,
          subjectId: subjectId,
          title: title,
          description: null,
          mastery: 100,
          estimatedMinutes: 20,
          createdAt: DateTime(2026, 1, 1),
          updatedAt: DateTime(2026, 1, 1),
        );

    final plan = AdaptiveStudyEngine.build(
      subjects: [
        makeSubject(51, 'رياضيات'),
        makeSubject(52, 'فيزياء'),
      ],
      lessons: [
        makeLesson(510, 51, 'الدوال'),
        makeLesson(520, 52, 'الحركة'),
      ],
      mistakes: const [],
      sessions: const [],
      lessonPrerequisites: const {520: [510]},
      availableMinutes: 60,
      now: DateTime(2026, 9, 1),
    );

    expect(plan, isNotEmpty);
    expect(plan.any((item) => item.lessonId == 520), isFalse);
    expect(
      plan.any(
        (item) => item.action == AdaptiveStudyAction.spacedReview &&
            item.unmetPrerequisiteLessonIds.contains(510),
      ),
      isFalse,
    );
  });
  test('linked due review does not double-count a due mistake', () {
    final now = DateTime(2026, 9, 1);
    final subject = Subject(
      id: 21,
      name: 'رياضيات',
      colorHex: '#3157D5',
      icon: null,
      coefficient: 5,
      targetMastery: 80,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );
    final lesson = Lesson(
      id: 21,
      subjectId: 21,
      title: 'المعادلات',
      description: null,
      mastery: 75,
      estimatedMinutes: 30,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );
    final mistake = Mistake(
      id: 21,
      questionId: null,
      subjectId: 21,
      lessonId: 21,
      category: 'understanding',
      note: null,
      repetitions: 1,
      mastery: 20,
      nextReviewAt: now,
      createdAt: now,
      updatedAt: now,
    );
    final inputs = {
      'subjects': [subject],
      'lessons': [lesson],
      'mistakes': [mistake],
    };
    final withoutReview = AdaptiveStudyEngine.build(
      subjects: inputs['subjects'] as List<Subject>,
      lessons: inputs['lessons'] as List<Lesson>,
      mistakes: inputs['mistakes'] as List<Mistake>,
      sessions: const [],
      availableMinutes: 30,
      now: now,
    );
    final withReview = AdaptiveStudyEngine.build(
      subjects: [subject],
      lessons: [lesson],
      mistakes: [mistake],
      sessions: const [],
      reviews: [
        Review(
          id: 21,
          flashcardId: null,
          mistakeId: 21,
          scheduledAt: now,
          completedAt: null,
          quality: null,
          intervalDays: 1,
          createdAt: now,
        ),
      ],
      availableMinutes: 30,
      now: now,
    );

    expect(withReview, hasLength(1));
    expect(withoutReview, hasLength(1));
    expect(withReview.single.priority, withoutReview.single.priority);
    expect(withReview.single.minutes, withoutReview.single.minutes);
    expect(withReview.single.reason, withoutReview.single.reason);
    expect(withReview.single.action, withoutReview.single.action);
  });

}
