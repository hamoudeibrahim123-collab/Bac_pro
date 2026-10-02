import 'package:archive/archive.dart';
import 'package:bac_pro/core/services/backup/backup_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const sha =
      '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

  Archive validArchive() {
    final archive = Archive()
      ..addFile(ArchiveFile.string('manifest.json', '{"format":"bac_pro_backup_v3"}'))
      ..addFile(ArchiveFile.bytes('files/$sha', <int>[37, 80, 68, 70, 45]));
    return archive;
  }

  List<Map<String, dynamic>> validManifest() => [
        {
          'sha256': sha,
          'fileName': 'lesson.pdf',
          'size': 5,
          'entry': 'files/$sha',
        },
      ];

  test('accepts the exact v3 archive shape', () {
    expect(
      () => BackupService.validateV3ArchiveStructure(
        validArchive(),
        validManifest(),
      ),
      returnsNormally,
    );
  });

  test('rejects unexpected archive entries', () {
    final archive = validArchive()
      ..addFile(ArchiveFile.string('unexpected.txt', 'x'));

    expect(
      () => BackupService.validateV3ArchiveStructure(
        archive,
        validManifest(),
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects duplicate manifest file references', () {
    final manifest = [...validManifest(), ...validManifest()];

    expect(
      () => BackupService.validateV3ArchiveStructure(
        validArchive(),
        manifest,
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects symbolic links', () {
    final archive = validArchive()
      ..addFile(ArchiveFile.symlink('files/link', '../lesson.pdf'));

    expect(
      () => BackupService.validateV3ArchiveStructure(
        archive,
        validManifest(),
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects path-like entry names even when the manifest points elsewhere', () {
    final archive = Archive()
      ..addFile(ArchiveFile.string('manifest.json', '{}'))
      ..addFile(ArchiveFile.bytes('files/../escape', <int>[37, 80, 68, 70, 45]));

    expect(
      () => BackupService.validateV3ArchiveStructure(
        archive,
        [
          {
            'sha256': sha,
            'fileName': 'lesson.pdf',
            'size': 5,
            'entry': 'files/$sha',
          },
        ],
      ),
      throwsA(isA<FormatException>()),
    );
  });
}
