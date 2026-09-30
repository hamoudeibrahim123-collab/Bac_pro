import 'dart:convert';

import 'package:drift/drift.dart';

import '../../database/app_database.dart';
import 'branch_subject_filter.dart';

class FoundationQuestionBankService {
  const FoundationQuestionBankService();

  static const minimumQuestions = 3;

  Future<Set<int>> ensureForBranch(
    AppDatabase db,
    String branch,
  ) async {
    const common = [
      'اللغة العربية',
      'اللغة الإنكليزية',
      'اللغة الفرنسية',
      'اللغة الروسية',
      'التربية الإسلامية',
      'التربية الوطنية',
      'التربية المسيحية',
    ];
    final branchSubjects = branch == BranchSubjectFilter.scientific
        ? const ['الرياضيات', 'الفيزياء', 'الكيمياء', 'علم الأحياء']
        : const ['الفلسفة', 'التاريخ', 'الجغرافية'];
    final existing = await db.select(db.subjects).get();
    for (final name in [...common, ...branchSubjects]) {
      final normalized = _normalize(name);
      final exists = existing.any((s) => _normalize(s.name) == normalized);
      if (!exists) {
        await db.into(db.subjects).insert(SubjectsCompanion.insert(name: name));
      }
    }
    final subjects = await db.select(db.subjects).get();
    final seeded = <int>{};

    for (final subject in subjects) {
      if (!BranchSubjectFilter.matches(branch: branch, subjectName: subject.name)) {
        continue;
      }
      final questions = await (db.select(db.questions)
            ..where((q) => q.subjectId.equals(subject.id)))
          .get();

      if (questions.length >= minimumQuestions) continue;
      final bank = _questionsFor(subject.name);
      if (bank.isEmpty) continue;

      final missing = minimumQuestions - questions.length;
      for (final item in bank.take(missing)) {
        await db.into(db.questions).insert(
          QuestionsCompanion.insert(
            subjectId: Value(subject.id),
            question: item.question,
            answer: item.answer,
            explanation: Value(item.explanation),
            source: const Value('foundation_bank'),
            optionsJson: Value(jsonEncode(item.options)),
            difficulty: Value(item.difficulty),
          ),
        );
      }
      seeded.add(subject.id);
    }

    return seeded;
  }

  List<_BankQuestion> _questionsFor(String subjectName) {
    final name = _normalize(subjectName);

    if (name.contains('رياضيات')) {
      return const [
        _BankQuestion(
          question: 'ما ناتج 7 + 5؟',
          answer: '12',
          options: ['10', '11', '12', '13'],
          explanation: 'نجمع 7 و5 فنحصل على 12.',
        ),
        _BankQuestion(
          question: 'إذا كان 3x = 15، فما قيمة x؟',
          answer: '5',
          options: ['3', '5', '6', '12'],
          explanation: 'نقسم الطرفين على 3، فنحصل على x = 5.',
        ),
        _BankQuestion(
          question: 'ما مشتقة x²؟',
          answer: '2x',
          options: ['x', '2x', 'x²', '2'],
          explanation: 'قاعدة القوة تعطي مشتقة x² وهي 2x.',
        ),
      ];
    }

    if (name.contains('فيزياء')) {
      return const [
        _BankQuestion(
          question: 'ما وحدة القوة في النظام الدولي؟',
          answer: 'نيوتن',
          options: ['جول', 'نيوتن', 'واط', 'باسكال'],
          explanation: 'القوة تقاس بالنيوتن.',
        ),
        _BankQuestion(
          question: 'ما العلاقة الأساسية للسرعة المتوسطة؟',
          answer: 'المسافة ÷ الزمن',
          options: ['الزمن ÷ المسافة', 'المسافة ÷ الزمن', 'القوة × الزمن', 'الكتلة ÷ الحجم'],
          explanation: 'السرعة المتوسطة تساوي المسافة المقطوعة مقسومة على الزمن.',
        ),
        _BankQuestion(
          question: 'ما رمز التسارع؟',
          answer: 'a',
          options: ['v', 'a', 'm', 'F'],
          explanation: 'يرمز للتسارع عادة بالحرف a.',
        ),
      ];
    }

    if (name.contains('كيمياء')) {
      return const [
        _BankQuestion(
          question: 'ما الصيغة الكيميائية للماء؟',
          answer: 'H2O',
          options: ['CO2', 'H2O', 'O2', 'NaCl'],
          explanation: 'جزيء الماء يتكون من ذرتي هيدروجين وذرة أكسجين.',
        ),
        _BankQuestion(
          question: 'ما عدد البروتونات في ذرة متعادلة يساوي؟',
          answer: 'عدد الإلكترونات',
          options: ['عدد النيوترونات', 'عدد الإلكترونات', 'ضعف الإلكترونات', 'صفر'],
          explanation: 'في الذرة المتعادلة يتساوى عدد البروتونات والإلكترونات.',
        ),
        _BankQuestion(
          question: 'ما قيمة pH للمحلول المتعادل تقريباً عند 25°C؟',
          answer: '7',
          options: ['1', '5', '7', '14'],
          explanation: 'المحلول المتعادل يكون pH له قريباً من 7 عند 25°C.',
        ),
      ];
    }

    if (name.contains('احياء') || name.contains('أحياء')) {
      return const [
        _BankQuestion(
          question: 'ما الوحدة الأساسية لبناء الكائنات الحية؟',
          answer: 'الخلية',
          options: ['النسيج', 'الخلية', 'العضو', 'الجهاز'],
          explanation: 'الخلية هي الوحدة الأساسية في بناء الكائنات الحية.',
        ),
        _BankQuestion(
          question: 'أين تحدث عملية البناء الضوئي أساساً؟',
          answer: 'البلاستيدات الخضراء',
          options: ['النواة', 'الميتوكوندريا', 'البلاستيدات الخضراء', 'الريبوسومات'],
          explanation: 'تحدث عملية البناء الضوئي في البلاستيدات الخضراء.',
        ),
        _BankQuestion(
          question: 'ما الجزيء الذي يحمل المعلومات الوراثية الأساسية؟',
          answer: 'DNA',
          options: ['ATP', 'DNA', 'الماء', 'الجلوكوز'],
          explanation: 'يحمل DNA معظم المعلومات الوراثية في الخلايا.',
        ),
      ];
    }

    if (name.contains('تاريخ')) {
      return const [
        _BankQuestion(
          question: 'ما المقصود بالمصدر التاريخي؟',
          answer: 'وثيقة أو أثر يساعد على دراسة الماضي',
          options: ['توقع للمستقبل', 'وثيقة أو أثر يساعد على دراسة الماضي', 'رأي شخصي فقط', 'خريطة طقس'],
          explanation: 'المصدر التاريخي دليل يستخدمه الباحث لفهم أحداث الماضي.',
        ),
        _BankQuestion(
          question: 'ما الخطوة الأساسية الأولى عند دراسة وثيقة تاريخية؟',
          answer: 'تحديد مصدرها وزمنها',
          options: ['حفظها فقط', 'تحديد مصدرها وزمنها', 'تغيير محتواها', 'حذفها'],
          explanation: 'تحديد المصدر والزمن يساعد على تقييم الوثيقة في سياقها.',
        ),
        _BankQuestion(
          question: 'ما الفرق بين السبب والنتيجة في الحدث التاريخي؟',
          answer: 'السبب يسبق الحدث ويسهم في حدوثه',
          options: ['لا فرق', 'السبب يسبق الحدث ويسهم في حدوثه', 'النتيجة تسبق السبب دائماً', 'كلاهما توقع'],
          explanation: 'السبب عامل يقود إلى الحدث، والنتيجة أثر ينتج عنه.',
        ),
      ];
    }

    if (name.contains('جغراف')) {
      return const [
        _BankQuestion(
          question: 'ما المقصود بالكثافة السكانية؟',
          answer: 'عدد السكان بالنسبة إلى وحدة المساحة',
          options: ['عدد السكان فقط', 'عدد السكان بالنسبة إلى وحدة المساحة', 'مساحة الدولة', 'معدل الأمطار'],
          explanation: 'الكثافة السكانية تربط عدد السكان بمساحة محددة.',
        ),
        _BankQuestion(
          question: 'ما الأداة التي تحدد المواقع على سطح الأرض بالإحداثيات؟',
          answer: 'الإحداثيات الجغرافية',
          options: ['الإحداثيات الجغرافية', 'الميزان', 'المجهر', 'البارومتر'],
          explanation: 'خطوط الطول ودوائر العرض تحدد المواقع جغرافياً.',
        ),
        _BankQuestion(
          question: 'ما الذي تقيسه درجة الحرارة؟',
          answer: 'مدى سخونة أو برودة الهواء',
          options: ['سرعة الرياح', 'مدى سخونة أو برودة الهواء', 'كمية السكان', 'طول النهر'],
          explanation: 'درجة الحرارة تصف حالة السخونة أو البرودة.',
        ),
      ];
    }

    if (name.contains('فلسف')) {
      return const [
        _BankQuestion(
          question: 'ما السؤال الفلسفي عادة؟',
          answer: 'سؤال يبحث في المبادئ والمعاني والحجج',
          options: ['سؤال حسابي فقط', 'سؤال يبحث في المبادئ والمعاني والحجج', 'تعليمات تشغيل جهاز', 'قائمة أسعار'],
          explanation: 'الفلسفة تهتم بفحص الأفكار والمبادئ والحجج بصورة نقدية.',
        ),
        _BankQuestion(
          question: 'ما المقصود بالحجة؟',
          answer: 'مجموعة أسباب تدعم نتيجة أو موقفاً',
          options: ['مجموعة أسباب تدعم نتيجة أو موقفاً', 'سؤال بلا جواب', 'حقيقة رياضية فقط', 'وصف لون'],
          explanation: 'الحجة تربط أسباباً بنتيجة بهدف دعم موقف أو استنتاج.',
        ),
        _BankQuestion(
          question: 'ما التفكير النقدي؟',
          answer: 'فحص الأدلة والاستدلال قبل قبول النتيجة',
          options: ['الحفظ دون فهم', 'فحص الأدلة والاستدلال قبل قبول النتيجة', 'رفض كل الآراء', 'تغيير السؤال'],
          explanation: 'التفكير النقدي يختبر الأدلة والمنطق قبل الحكم على النتيجة.',
        ),
      ];
    }

    if (name.contains('عربي') || name.contains('اللغة العربي')) {
      return const [
        _BankQuestion(
          question: 'ما الفاعل في الجملة: كتبَ الطالبُ الدرسَ؟',
          answer: 'الطالب',
          options: ['كتب', 'الطالب', 'الدرس', 'الجملة'],
          explanation: 'الطالب هو من قام بالفعل، لذلك هو الفاعل.',
        ),
        _BankQuestion(
          question: 'ما نوع كلمة «في»؟',
          answer: 'حرف جر',
          options: ['اسم', 'فعل', 'حرف جر', 'صفة'],
          explanation: 'في من حروف الجر.',
        ),
        _BankQuestion(
          question: 'ما جمع كلمة «كتاب»؟',
          answer: 'كتب',
          options: ['كاتب', 'كتابة', 'كتب', 'مكتبة'],
          explanation: 'جمع كتاب هو كتب.',
        ),
      ];
    }

    if (name.contains('انكليزي') || name.contains('انجليزي') || name.contains('انكليز')) {
      return const [
        _BankQuestion(
          question: 'Choose the correct form: She ___ to school every day.',
          answer: 'goes',
          options: ['go', 'goes', 'going', 'gone'],
          explanation: 'مع She في المضارع البسيط نستخدم goes.',
        ),
        _BankQuestion(
          question: 'What is the opposite of "easy"?',
          answer: 'difficult',
          options: ['small', 'difficult', 'early', 'quiet'],
          explanation: 'عكس easy هو difficult.',
        ),
        _BankQuestion(
          question: 'Choose the past of "write".',
          answer: 'wrote',
          options: ['writes', 'writing', 'wrote', 'written'],
          explanation: 'الماضي البسيط من write هو wrote.',
        ),
      ];
    }

    if (name.contains('فرنسي')) {
      return const [
        _BankQuestion(
          question: 'Complétez: Je ___ étudiant.',
          answer: 'suis',
          options: ['suis', 'es', 'est', 'sommes'],
          explanation: 'مع Je نستخدم suis من الفعل être.',
        ),
        _BankQuestion(
          question: 'Quel est le contraire de « grand » ?',
          answer: 'petit',
          options: ['petit', 'vite', 'beau', 'long'],
          explanation: 'عكس grand هو petit.',
        ),
        _BankQuestion(
          question: 'Complétez: Nous ___ une leçon.',
          answer: 'avons',
          options: ['ai', 'as', 'a', 'avons'],
          explanation: 'مع Nous نستخدم avons من الفعل avoir.',
        ),
      ];
    }

    if (name.contains('تربيه وطني') || name.contains('تربية وطني')) {
      return const [
        _BankQuestion(
          question: 'ما المقصود بالمواطنة؟',
          answer: 'الحقوق والواجبات والمشاركة في المجتمع',
          options: ['السفر فقط', 'الحقوق والواجبات والمشاركة في المجتمع', 'الدراسة فقط', 'العمل فقط'],
          explanation: 'المواطنة تشمل حقوق الفرد وواجباته ومشاركته في المجتمع.',
        ),
        _BankQuestion(
          question: 'ما وظيفة القانون في المجتمع؟',
          answer: 'تنظيم الحقوق والواجبات والعلاقات',
          options: ['تنظيم الحقوق والواجبات والعلاقات', 'منع التعليم', 'تحديد الطقس', 'تغيير التاريخ'],
          explanation: 'القانون ينظم العلاقات والحقوق والواجبات داخل المجتمع.',
        ),
        _BankQuestion(
          question: 'ما معنى المسؤولية الاجتماعية؟',
          answer: 'تحمل الفرد مسؤولية أثر أفعاله في المجتمع',
          options: ['تجنب المجتمع', 'تحمل الفرد مسؤولية أثر أفعاله في المجتمع', 'العمل منفرداً دائماً', 'رفض القوانين'],
          explanation: 'المسؤولية الاجتماعية تعني مراعاة أثر السلوك في الآخرين والمجتمع.',
        ),
      ];
    }

    if (name.contains('اسلام') || name.contains('إسلام')) {
      return const [
        _BankQuestion(
          question: 'كم عدد الصلوات المفروضة في اليوم والليلة؟',
          answer: 'خمس',
          options: ['ثلاث', 'أربع', 'خمس', 'ست'],
          explanation: 'الصلوات المفروضة خمس في اليوم والليلة.',
        ),
        _BankQuestion(
          question: 'ما أول أركان الإسلام؟',
          answer: 'الشهادتان',
          options: ['الصوم', 'الشهادتان', 'الزكاة', 'الحج'],
          explanation: 'أول أركان الإسلام الشهادتان.',
        ),
        _BankQuestion(
          question: 'ما المقصود بالزكاة؟',
          answer: 'عبادة مالية مفروضة بشروطها',
          options: ['عبادة مالية مفروضة بشروطها', 'صلاة نافلة', 'رحلة', 'قراءة فقط'],
          explanation: 'الزكاة عبادة مالية مفروضة على من تحققت فيه شروطها.',
        ),
      ];
    }

    return const [];
  }

  String _normalize(String value) => value
      .trim()
      .toLowerCase()
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي');
}

class _BankQuestion {
  const _BankQuestion({
    required this.question,
    required this.answer,
    required this.options,
    required this.explanation,
    this.difficulty = 1,
  });

  final String question;
  final String answer;
  final List<String> options;
  final String explanation;
  final int difficulty;
}
