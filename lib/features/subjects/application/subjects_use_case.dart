import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/subjects_repository.dart';
import '../../../database/database_provider.dart';

final subjectsUseCaseProvider = Provider<SubjectsUseCase>((ref) {
  return SubjectsUseCase(ref.watch(subjectsRepositoryProvider));
});

class SubjectsUseCase {
  final SubjectsRepository repository;
  const SubjectsUseCase(this.repository);

  Future<int> addSubject({
    required String name,
    String colorHex = '#3157D5',
    String? icon,
    int coefficient = 1,
    int targetMastery = 80,
  }) =>
      repository.addSubject(
        name: name,
        colorHex: colorHex,
        icon: icon,
        coefficient: coefficient,
        targetMastery: targetMastery,
      );

  Future<void> updateSubject({
    required int id,
    required String name,
    required int coefficient,
    required int targetMastery,
  }) =>
      repository.updateSubject(
        id: id,
        name: name,
        coefficient: coefficient,
        targetMastery: targetMastery,
      );

  Future<int> addLesson({
    required int subjectId,
    required String title,
    String? description,
    int estimatedMinutes = 30,
    int mastery = 0,
  }) =>
      repository.addLesson(
        subjectId: subjectId,
        title: title,
        description: description,
        estimatedMinutes: estimatedMinutes,
        mastery: mastery,
      );

  Future<void> updateLesson({
    required int id,
    required String title,
    String? description,
    required int estimatedMinutes,
    required int mastery,
  }) =>
      repository.updateLesson(
        id: id,
        title: title,
        description: description,
        estimatedMinutes: estimatedMinutes,
        mastery: mastery,
      );

  Future<void> deleteLesson(int id) => repository.deleteLesson(id);
  Future<void> deleteSubject(int id) => repository.deleteSubject(id);
}
