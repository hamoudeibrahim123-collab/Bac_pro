import 'package:bac_pro/core/services/backup/backup_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('backup preference allowlist preserves user state without secrets', () {
    expect(
      BackupService.shouldBackupPreferenceKey('theme_mode'),
      isTrue,
    );
    expect(
      BackupService.shouldBackupPreferenceKey('learning_memory_updated_at'),
      isTrue,
    );
    expect(
      BackupService.shouldBackupPreferenceKey('plan_day_scientific'),
      isTrue,
    );
    expect(
      BackupService.shouldBackupPreferenceKey(
        'plan_completed_items_literary',
      ),
      isTrue,
    );
    expect(
      BackupService.shouldBackupPreferenceKey('subject_level_score_42'),
      isTrue,
    );
    expect(
      BackupService.shouldBackupPreferenceKey('branch_level_score_scientific'),
      isTrue,
    );
    expect(
      BackupService.shouldBackupPreferenceKey('unrelated_future_secret'),
      isFalse,
    );
  });
}
