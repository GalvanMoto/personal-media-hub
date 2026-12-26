import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

const Uuid _uuidGenerator = Uuid();

/// Generates a random UUID v4 identifier for Drift `clientDefault` columns.
/// Kept public in `converters.dart` so generated `app_database.g.dart` can invoke it.
String newRecordId() => _uuidGenerator.v4();

/// Shared media categories stored in Drift and used across repositories.
enum MediaType {
  video('video'),
  audio('audio'),
  image('image');

  const MediaType(this.storageKey);
  final String storageKey;

  static MediaType fromKey(String raw) => MediaType.values.firstWhere(
        (e) => e.storageKey == raw,
        orElse: () => throw ArgumentError.value(raw, 'raw', 'Unknown MediaType'),
      );
}

/// Source provider backing a stored [MediaFolder] or [MediaFile].
enum StorageSource {
  mediastore('mediastore'),
  saf('saf');

  const StorageSource(this.storageKey);
  final String storageKey;

  static StorageSource fromKey(String raw) => StorageSource.values.firstWhere(
        (e) => e.storageKey == raw,
        orElse: () => throw ArgumentError.value(raw, 'raw', 'Unknown StorageSource'),
      );
}

/// Supported cloud providers for OAuth connections and upload queues.
enum CloudProvider {
  googleDrive('google_drive'),
  youtube('youtube');

  const CloudProvider(this.storageKey);
  final String storageKey;

  static CloudProvider fromKey(String raw) => CloudProvider.values.firstWhere(
        (e) => e.storageKey == raw,
        orElse: () => throw ArgumentError.value(raw, 'raw', 'Unknown CloudProvider'),
      );
}

/// Non-negotiable YouTube privacy rule: default MUST ALWAYS be [private].
enum YouTubePrivacyStatus {
  private('private'),
  unlisted('unlisted'),
  public('public');

  const YouTubePrivacyStatus(this.apiValue);
  final String apiValue;

  static const YouTubePrivacyStatus safeDefault = YouTubePrivacyStatus.private;

  static YouTubePrivacyStatus fromApiValue(String? raw) {
    return switch (raw) {
      'unlisted' => YouTubePrivacyStatus.unlisted,
      'public' => YouTubePrivacyStatus.public,
      _ => YouTubePrivacyStatus.private,
    };
  }
}

/// Lifecycle states of persistent resumable uploads.
enum UploadTaskStatus {
  queued('queued'),
  optimizing('optimizing'),
  uploading('uploading'),
  paused('paused'),
  waitingNetwork('waiting_network'),
  completed('completed'),
  failed('failed'),
  cancelled('cancelled');

  const UploadTaskStatus(this.storageKey);
  final String storageKey;

  static UploadTaskStatus fromKey(String raw) => UploadTaskStatus.values.firstWhere(
        (e) => e.storageKey == raw,
        orElse: () => UploadTaskStatus.queued,
      );
}

/// Drift TypeConverters keeping column storage explicit and queryable.
class MediaTypeConverter extends TypeConverter<MediaType, String> {
  const MediaTypeConverter();

  @override
  MediaType fromSql(String fromDb) => MediaType.fromKey(fromDb);

  @override
  String toSql(MediaType value) => value.storageKey;
}

class StorageSourceConverter extends TypeConverter<StorageSource, String> {
  const StorageSourceConverter();

  @override
  StorageSource fromSql(String fromDb) => StorageSource.fromKey(fromDb);

  @override
  String toSql(StorageSource value) => value.storageKey;
}

class CloudProviderConverter extends TypeConverter<CloudProvider, String> {
  const CloudProviderConverter();

  @override
  CloudProvider fromSql(String fromDb) => CloudProvider.fromKey(fromDb);

  @override
  String toSql(CloudProvider value) => value.storageKey;
}

class YouTubePrivacyConverter extends TypeConverter<YouTubePrivacyStatus, String> {
  const YouTubePrivacyConverter();

  @override
  YouTubePrivacyStatus fromSql(String fromDb) => YouTubePrivacyStatus.fromApiValue(fromDb);

  @override
  String toSql(YouTubePrivacyStatus value) => value.apiValue;
}

class UploadTaskStatusConverter extends TypeConverter<UploadTaskStatus, String> {
  const UploadTaskStatusConverter();

  @override
  UploadTaskStatus fromSql(String fromDb) => UploadTaskStatus.fromKey(fromDb);

  @override
  String toSql(UploadTaskStatus value) => value.storageKey;
}
