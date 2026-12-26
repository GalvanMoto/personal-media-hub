import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_media_hub/core/database/app_database.dart';
import 'package:personal_media_hub/core/database/converters.dart';
import 'package:personal_media_hub/core/theme/app_theme.dart';
import 'package:personal_media_hub/shared/repositories/settings_repository.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('settings repository persists and streams theme preset', () async {
    final repo = DriftSettingsRepository(db.foundationDao);

    expect(await repo.getThemePreset(), AppThemePreset.dark);

    await repo.setThemePreset(AppThemePreset.amoled);
    expect(await repo.getThemePreset(), AppThemePreset.amoled);
    expect(await repo.watchThemePreset().first, AppThemePreset.amoled);
  });

  test('media tables enforce UUID keys, foreign keys, and safe YouTube privacy default', () async {
    final now = DateTime.now().millisecondsSinceEpoch;

    final folderId = await db.into(db.mediaFolders).insert(
          MediaFoldersCompanion.insert(
            sourceType: StorageSource.mediastore,
            uri: 'content://media/external/video/bucket/1',
            displayName: 'Camera',
            createdAtMs: now,
            updatedAtMs: now,
          ),
        );
    final folder = await db.select(db.mediaFolders).getSingle();
    expect(folder.id.length, greaterThanOrEqualTo(32));
    expect(folderId, greaterThan(0));

    await db.into(db.mediaFiles).insert(
          MediaFilesCompanion.insert(
            contentUri: 'content://media/external/video/media/42',
            folderId: Value(folder.id),
            mediaType: MediaType.video,
            title: 'Sample Clip',
            displayName: 'sample.mp4',
            mimeType: 'video/mp4',
            sizeBytes: 1024,
            dateAddedMs: now,
            dateModifiedMs: now,
            createdAtMs: now,
            updatedAtMs: now,
          ),
        );
    final media = await db.select(db.mediaFiles).getSingle();

    await db.into(db.uploadTasks).insert(
          UploadTasksCompanion.insert(
            mediaFileId: Value(media.id),
            provider: CloudProvider.youtube,
            sourceUri: media.contentUri,
            displayName: media.displayName,
            mimeType: media.mimeType,
            totalBytes: media.sizeBytes,
            payloadJson: '{}',
            createdAtMs: now,
            updatedAtMs: now,
          ),
        );
    final task = await db.select(db.uploadTasks).getSingle();
    expect(task.privacyStatus, YouTubePrivacyStatus.private);
  });
}
