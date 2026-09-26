import 'package:drift/drift.dart';

import '../../../database/app_database.dart';
import '../../../database/database_provider.dart';

class SubjectsRepository {
  final AppDatabase db;
  const SubjectsRepository(this.db);

  Stream<List<Subject>> watchAll() => (db.select(
    db.subjects,
  )..orderBy([(t) => OrderingTerm(expression: t.name)])).watch();

  Stream<Subject> watchById(int id) =>
      (db.select(db.subjects)..where((t) => t.id.equals(id))).watchSingle();

  Stream<List<Lesson>> watchLessons(int subjectId) =>
      (db.select(db.lessons)
            ..where((t) => t.subjectId.equals(subjectId))
            ..orderBy([(t) => OrderingTerm(expression: t.createdAt)]))
          .watch();

  Future<int> addSubject({
    required String name,
    String colorHex = '#3157D5',
    String? icon,
    int coefficient = 1,
    int targetMastery = 80,
  }) => db
      .into(db.subjects)
      .insert(
        SubjectsCompanion.insert(
          name: name.trim(),
          colorHex: Value(colorHex),
          icon: Value(icon),
          coefficient: Value(coefficient.clamp(1, 10)),
          targetMastery: Value(targetMastery.clamp(0, 100)),
        ),
      );

  Future<void> updateSubject({
    required int id,
    required String name,
    required int coefficient,
    required int targetMastery,
  }) async {
    await (db.update(db.subjects)..where((t) => t.id.equals(id))).write(
      SubjectsCompanion(
        name: Value(name.trim()),
        coefficient: Value(coefficient.clamp(1, 10)),
        targetMastery: Value(targetMastery.clamp(0, 100)),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<int> addLesson({
    required int subjectId,
    required String title,
    String? description,
    int estimatedMinutes = 30,
    int mastery = 0,
  }) => db
      .into(db.lessons)
      .insert(
        LessonsCompanion.insert(
          subjectId: subjectId,
          title: title.trim(),
          description: Value(
            description?.trim().isEmpty == true ? null : description?.trim(),
          ),
          estimatedMinutes: Value(estimatedMinutes.clamp(5, 1440)),
          mastery: Value(mastery.clamp(0, 100)),
        ),
      );

  Future<void> updateLesson({
    required int id,
    required String title,
    String? description,
    required int estimatedMinutes,
    required int mastery,
  }) async {
    await (db.update(db.lessons)..where((t) => t.id.equals(id))).write(
      LessonsCompanion(
        title: Value(title.trim()),
        description: Value(
          description?.trim().isEmpty == true ? null : description?.trim(),
        ),
        estimatedMinutes: Value(estimatedMinutes.clamp(5, 1440)),
        mastery: Value(mastery.clamp(0, 100)),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> deleteLesson(int id) =>
      (db.delete(db.lessons)..where((t) => t.id.equals(id))).go();

  Future<void> deleteSubject(int id) async {
    await db.transaction(() async {
      final lessonRows = await (db.select(
        db.lessons,
      )..where((t) => t.subjectId.equals(id))).get();
      final lessonIds = lessonRows.map((x) => x.id).toSet();

      final mistakeRows = await (db.select(
        db.mistakes,
      )..where((t) => t.subjectId.equals(id))).get();
      final mistakeIds = mistakeRows.map((x) => x.id).toSet();
      if (mistakeIds.isNotEmpty) {
        await (db.delete(
          db.reviews,
        )..where((t) => t.mistakeId.isIn(mistakeIds))).go();
      }

      final flashcardRows = await (db.select(
        db.flashcards,
      )..where((t) => t.subjectId.equals(id))).get();
      final flashcardIds = flashcardRows.map((x) => x.id).toSet();
      if (flashcardIds.isNotEmpty) {
        await (db.delete(
          db.reviews,
        )..where((t) => t.flashcardId.isIn(flashcardIds))).go();
      }

      await (db.delete(db.mistakes)..where((t) => t.subjectId.equals(id))).go();
      await (db.delete(
        db.flashcards,
      )..where((t) => t.subjectId.equals(id))).go();
      final subjectQuestions = await (db.select(
        db.questions,
      )..where((q) => q.subjectId.equals(id))).get();
      final subjectQuestionIds = subjectQuestions.map((q) => q.id).toSet();
      if (subjectQuestionIds.isNotEmpty) {
        await (db.update(db.examQuestions)
              ..where((t) => t.sourceQuestionId.isIn(subjectQuestionIds)))
            .write(const ExamQuestionsCompanion(sourceQuestionId: Value(null)));
        await (db.delete(
          db.questions,
        )..where((t) => t.id.isIn(subjectQuestionIds))).go();
      }
      await (db.delete(db.notes)..where((t) => t.subjectId.equals(id))).go();
      await (db.delete(db.formulas)..where((t) => t.subjectId.equals(id))).go();
      await (db.delete(db.tasks)..where((t) => t.subjectId.equals(id))).go();
      await (db.delete(
        db.studySessions,
      )..where((t) => t.subjectId.equals(id))).go();

      final papers = await (db.select(
        db.examPapers,
      )..where((t) => t.subjectId.equals(id))).get();
      final paperIds = papers.map((x) => x.id).toSet();
      if (paperIds.isNotEmpty) {
        final examQuestions = await (db.select(
          db.examQuestions,
        )..where((t) => t.paperId.isIn(paperIds))).get();
        final examQuestionIds = examQuestions.map((x) => x.id).toSet();
        if (examQuestionIds.isNotEmpty) {
          await (db.delete(
            db.examAttemptAnswers,
          )..where((t) => t.questionId.isIn(examQuestionIds))).go();
          await (db.delete(
            db.examQuestions,
          )..where((t) => t.id.isIn(examQuestionIds))).go();
        }
        await (db.delete(
          db.examAttempts,
        )..where((t) => t.paperId.isIn(paperIds))).go();
        await (db.delete(
          db.examPapers,
        )..where((t) => t.id.isIn(paperIds))).go();
      }

      final docs = await (db.select(
        db.curriculumDocuments,
      )..where((t) => t.subjectId.equals(id))).get();
      final docIds = docs.map((x) => x.id).toSet();
      if (docIds.isNotEmpty) {
        await (db.delete(
          db.curriculumChunks,
        )..where((t) => t.documentId.isIn(docIds))).go();
        await (db.delete(
          db.curriculumDocuments,
        )..where((t) => t.id.isIn(docIds))).go();
      }

      if (lessonIds.isNotEmpty) {
        await (db.delete(db.lessons)..where((t) => t.id.isIn(lessonIds))).go();
      }
      await (db.delete(db.subjects)..where((t) => t.id.equals(id))).go();
    });
  }
}
