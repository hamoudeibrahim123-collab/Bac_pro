import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'branch_subject_filter.dart';

final studentBranchProvider = FutureProvider<String?>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  final branch = prefs.getString('onboarding_branch');
  if (branch == BranchSubjectFilter.scientific ||
      branch == BranchSubjectFilter.literary) {
    return branch;
  }
  return null;
});

Future<void> invalidateBranchScopedState(Ref ref) async {
  ref.invalidate(studentBranchProvider);
  ref.invalidate(subjectsProvider);
}
