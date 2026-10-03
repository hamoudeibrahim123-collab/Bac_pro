import 'package:drift/drift.dart';

part 'app_database.g.dart';

class Subjects extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get colorHex => text().withDefault(const Constant('#3157D5'))();
  TextColumn get icon => text().nullable()();
  IntColumn get coefficient => integer().withDefault(const Constant(1))();
  IntColumn get targetMastery => integer().withDefault(const Constant(80))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

class Lessons extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get subjectId => integer().references(Subjects, #id)();
  TextColumn get title => text()();
  TextColumn get description => text().nullable()();
  IntColumn get mastery => integer().withDefault(const Constant(0))();
  IntColumn get estimatedMinutes => integer().withDefault(const Constant(30))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

class Tasks extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text()();
  TextColumn get description => text().nullable()();
  IntColumn get subjectId => integer().nullable().references(Subjects, #id)();
  IntColumn get lessonId => integer().nullable().references(Lessons, #id)();
  DateTimeColumn get dueDate => dateTime().nullable()();
  IntColumn get priority => integer().withDefault(const Constant(2))();
  IntColumn get estimatedMinutes => integer().withDefault(const Constant(30))();
  BoolColumn get completed => boolean().withDefault(const Constant(false))();
  DateTimeColumn get completedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

class Flashcards extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get subjectId => integer().nullable().references(Subjects, #id)();
  IntColumn get lessonId => integer().nullable().references(Lessons, #id)();
  TextColumn get front => text()();
  TextColumn get back => text()();
  TextColumn get tags => text().withDefault(const Constant(''))();
  IntColumn get difficulty => integer().withDefault(const Constant(2))();
  IntColumn get repetitions => integer().withDefault(const Constant(0))();
  DateTimeColumn get nextReviewAt => dateTime().nullable()();
  DateTimeColumn get lastReviewedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class Questions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get subjectId => integer().nullable().references(Subjects, #id)();
  IntColumn get lessonId => integer().nullable().references(Lessons, #id)();
  TextColumn get question => text()();
  TextColumn get answer => text()();
  TextColumn get optionsJson => text().nullable()();
  TextColumn get explanation => text().nullable()();
  TextColumn get source => text().nullable()();
  IntColumn get difficulty => integer().withDefault(const Constant(2))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class Mistakes extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get questionId => integer().nullable().references(Questions, #id)();
  IntColumn get subjectId => integer().nullable().references(Subjects, #id)();
  IntColumn get lessonId => integer().nullable().references(Lessons, #id)();
  TextColumn get category =>
      text().withDefault(const Constant('understanding'))();
  TextColumn get note => text().nullable()();
  IntColumn get repetitions => integer().withDefault(const Constant(1))();
  IntColumn get mastery => integer().withDefault(const Constant(0))();
  DateTimeColumn get nextReviewAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

class Notes extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get subjectId => integer().nullable().references(Subjects, #id)();
  IntColumn get lessonId => integer().nullable().references(Lessons, #id)();
  TextColumn get title => text()();
  TextColumn get content => text()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

class Formulas extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get subjectId => integer().nullable().references(Subjects, #id)();
  IntColumn get lessonId => integer().nullable().references(Lessons, #id)();
  TextColumn get name => text()();
  TextColumn get expression => text()();
  TextColumn get description => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

class Reviews extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get flashcardId =>
      integer().nullable().references(Flashcards, #id)();
  IntColumn get mistakeId => integer().nullable().references(Mistakes, #id)();
  DateTimeColumn get scheduledAt => dateTime()();
  DateTimeColumn get completedAt => dateTime().nullable()();
  IntColumn get quality => integer().nullable()();
  IntColumn get intervalDays => integer().withDefault(const Constant(1))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class CurriculumDocuments extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get subjectId => integer().nullable().references(Subjects, #id)();
  IntColumn get lessonId => integer().nullable().references(Lessons, #id)();
  TextColumn get title => text()();
  TextColumn get fileName => text()();
  TextColumn get localPath => text()();
  TextColumn get sourceType =>
      text().withDefault(const Constant('curriculum'))();
  TextColumn get sha256 => text()();
  IntColumn get pageCount => integer().withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('imported'))();
  TextColumn get errorMessage => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

class CurriculumChunks extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get documentId => integer().references(CurriculumDocuments, #id)();
  IntColumn get subjectId => integer().nullable().references(Subjects, #id)();
  IntColumn get lessonId => integer().nullable().references(Lessons, #id)();
  IntColumn get pageNumber => integer()();
  IntColumn get chunkIndex => integer()();
  TextColumn get content => text().named('text')();
  TextColumn get normalizedText => text()();
  IntColumn get tokenEstimate => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class ExamPapers extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get year => integer()();
  TextColumn get branch => text()();
  IntColumn get subjectId => integer().nullable().references(Subjects, #id)();
  TextColumn get session => text()();
  TextColumn get examType => text().withDefault(const Constant('official'))();
  TextColumn get title => text()();
  @ReferenceName('questionExamPapers')
  IntColumn get questionDocumentId =>
      integer().nullable().references(CurriculumDocuments, #id)();
  @ReferenceName('solutionExamPapers')
  IntColumn get solutionDocumentId =>
      integer().nullable().references(CurriculumDocuments, #id)();
  @ReferenceName('markingRubricExamPapers')
  IntColumn get markingRubricDocumentId =>
      integer().nullable().references(CurriculumDocuments, #id)();
  TextColumn get sourceUrl => text().nullable()();
  IntColumn get durationMinutes => integer().nullable()();
  DateTimeColumn get examDate => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class ExamQuestions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get paperId => integer().references(ExamPapers, #id)();
  IntColumn get sourceQuestionId =>
      integer().nullable().references(Questions, #id)();
  IntColumn get questionNumber => integer()();
  TextColumn get content => text().named('text')();
  TextColumn get answer => text().nullable()();
  TextColumn get rubric => text().nullable()();
  IntColumn get mark => integer().nullable()();
  IntColumn get lessonId => integer().nullable().references(Lessons, #id)();
  IntColumn get difficulty => integer().withDefault(const Constant(2))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class ExamAttempts extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get paperId => integer().nullable().references(ExamPapers, #id)();
  TextColumn get title => text()();
  IntColumn get totalQuestions => integer()();
  IntColumn get answeredQuestions => integer().withDefault(const Constant(0))();
  IntColumn get correctQuestions => integer().withDefault(const Constant(0))();
  IntColumn get durationSeconds => integer().withDefault(const Constant(0))();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get finishedAt => dateTime().nullable()();
}

class ExamAttemptAnswers extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get attemptId => integer().references(ExamAttempts, #id)();
  IntColumn get questionId => integer().references(ExamQuestions, #id)();
  BoolColumn get correct => boolean()();
  DateTimeColumn get answeredAt => dateTime().withDefault(currentDateAndTime)();
}

class StudySessions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get subjectId => integer().nullable().references(Subjects, #id)();
  IntColumn get lessonId => integer().nullable().references(Lessons, #id)();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  IntColumn get durationMinutes => integer()();
  BoolColumn get isFocusSession =>
      boolean().withDefault(const Constant(true))();
  TextColumn get sessionType => text().withDefault(const Constant('study'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

@DriftDatabase(
  tables: [
    Subjects,
    Lessons,
    Tasks,
    Flashcards,
    Questions,
    Mistakes,
    Reviews,
    Notes,
    Formulas,
    StudySessions,
    CurriculumDocuments,
    CurriculumChunks,
    ExamPapers,
    ExamQuestions,
    ExamAttempts,
    ExamAttemptAnswers,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 14;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) async {
      await migrator.createAll();
      await customStatement(
        'CREATE UNIQUE INDEX IF NOT EXISTS exam_attempt_answers_attempt_question_idx '
        'ON exam_attempt_answers (attempt_id, question_id)',
      );
      await customStatement(
        'CREATE UNIQUE INDEX IF NOT EXISTS curriculum_documents_sha256_idx '
        'ON curriculum_documents (sha256)',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS flashcards_next_review_idx '
        'ON flashcards (next_review_at)',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS mistakes_next_review_idx '
        'ON mistakes (next_review_at)',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS reviews_scheduled_completed_idx '
        'ON reviews (scheduled_at, completed_at)',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS curriculum_chunks_scope_idx '
        'ON curriculum_chunks (subject_id, lesson_id, document_id)',
      );
      await customStatement(
        'CREATE VIRTUAL TABLE IF NOT EXISTS curriculum_search USING fts5('
        'chunk_id UNINDEXED, document_id UNINDEXED, title, normalized_text)',
      );
    },
    onUpgrade: (migrator, from, to) async {
      if (from < 2) {
        await migrator.createTable(studySessions);
      }
      if (from < 3) {
        await migrator.createTable(flashcards);
        await migrator.createTable(questions);
        await migrator.createTable(mistakes);
        await migrator.createTable(reviews);
      }
      if (from < 4) {
        await migrator.createTable(curriculumDocuments);
        await migrator.createTable(curriculumChunks);
      }
      if (from < 5) {
        await migrator.createTable(examPapers);
        await migrator.createTable(examQuestions);
      }
      if (from < 7) {
        await migrator.createTable(examAttempts);
        await migrator.createTable(examAttemptAnswers);
      }
      if (from < 8) {
        await migrator.addColumn(examPapers, examPapers.examDate);
      }
      if (from < 9) {
        await customStatement(
          'DELETE FROM exam_attempt_answers '
          'WHERE id NOT IN (SELECT MIN(id) FROM exam_attempt_answers GROUP BY attempt_id, question_id)',
        );
        await customStatement(
          'CREATE UNIQUE INDEX IF NOT EXISTS exam_attempt_answers_attempt_question_idx '
          'ON exam_attempt_answers (attempt_id, question_id)',
        );
      }
      if (from < 10) {
        await migrator.addColumn(examQuestions, examQuestions.sourceQuestionId);
      }
      if (from < 12) {
        await migrator.createTable(notes);
      }
      if (from < 13) {
        await migrator.createTable(formulas);
      }
      if (from < 11) {
        await customStatement(
          'UPDATE exam_papers '
          'SET question_document_id = ('
          'SELECT MIN(d2.id) FROM curriculum_documents d2 '
          'WHERE d2.sha256 = (SELECT sha256 FROM curriculum_documents d WHERE d.id = exam_papers.question_document_id)'
          ') '
          'WHERE question_document_id IN ('
          'SELECT d.id FROM curriculum_documents d '
          'WHERE d.id <> (SELECT MIN(d2.id) FROM curriculum_documents d2 WHERE d2.sha256 = d.sha256)'
          ')',
        );
        await customStatement(
          'UPDATE exam_papers '
          'SET solution_document_id = ('
          'SELECT MIN(d2.id) FROM curriculum_documents d2 '
          'WHERE d2.sha256 = (SELECT sha256 FROM curriculum_documents d WHERE d.id = exam_papers.solution_document_id)'
          ') '
          'WHERE solution_document_id IN ('
          'SELECT d.id FROM curriculum_documents d '
          'WHERE d.id <> (SELECT MIN(d2.id) FROM curriculum_documents d2 WHERE d2.sha256 = d.sha256)'
          ')',
        );
        await customStatement(
          'DELETE FROM curriculum_chunks '
          'WHERE document_id IN ('
          'SELECT d.id FROM curriculum_documents d '
          'WHERE d.id <> (SELECT MIN(d2.id) FROM curriculum_documents d2 WHERE d2.sha256 = d.sha256)'
          ')',
        );
        await customStatement(
          'DELETE FROM curriculum_documents '
          'WHERE id NOT IN (SELECT MIN(id) FROM curriculum_documents GROUP BY sha256)',
        );
        await customStatement(
          'CREATE UNIQUE INDEX IF NOT EXISTS curriculum_documents_sha256_idx '
          'ON curriculum_documents (sha256)',
        );
      }
      if (from < 14) {
        await customStatement(
          'CREATE INDEX IF NOT EXISTS flashcards_next_review_idx '
          'ON flashcards (next_review_at)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS mistakes_next_review_idx '
          'ON mistakes (next_review_at)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS reviews_scheduled_completed_idx '
          'ON reviews (scheduled_at, completed_at)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS curriculum_chunks_scope_idx '
          'ON curriculum_chunks (subject_id, lesson_id, document_id)',
        );
        await customStatement(
          'CREATE VIRTUAL TABLE IF NOT EXISTS curriculum_search USING fts5('
          'chunk_id UNINDEXED, document_id UNINDEXED, title, normalized_text)',
        );
        await customStatement('DELETE FROM curriculum_search');
        await customStatement(
          'INSERT INTO curriculum_search (chunk_id, document_id, title, normalized_text) '
          'SELECT c.id, c.document_id, d.title, c.normalized_text '
          'FROM curriculum_chunks c JOIN curriculum_documents d ON d.id = c.document_id',
        );
      }
    },
    beforeOpen: (details) async {
      if (details.hadUpgrade) {
        // Future-safe migration hook. Keep this deterministic and local.
      }
    },
  );
}
