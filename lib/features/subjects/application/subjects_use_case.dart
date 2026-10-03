import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../database/database_provider.dart';
import '../data/subjects_repository.dart';

final subjectsUseCaseProvider = Provider<SubjectsUseCase>((ref) {
  return SubjectsUseCase(ref.watch(subjectsRepositoryProvider));
});

class SubjectsUseCase {
  final SubjectsRepository repository;

  const SubjectsUseCase(this.repository);

  Future<void> updateSubject({
    required int id,
    required String name,
    required int coefficient,
    required int targetMastery,
  }) => repository.updateSubject(
    id: id,
    name: name,
    coefficient: coefficient,
    targetMastery: targetMastery,
  );

  Future<int> addLesson({
    required int subjectId,
    required String title,
    int estimatedMinutes = 30,
  }) => repository.addLesson(
    subjectId: subjectId,
    title: title,
    estimatedMinutes: estimatedMinutes,
  );

  Future<int> addSubject({
    required String name,
    String colorHex = '#3157D5',
    String? icon,
    int coefficient = 1,
    int targetMastery = 80,
  }) {
    return repository.addSubject(
      name: name,
      colorHex: colorHex,
      icon: icon,
      coefficient: coefficient,
      targetMastery: targetMastery,
    );
  }
}
