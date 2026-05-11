import 'package:isar/isar.dart';

// This file defines the Isar schema classes for local storage.
// Run `dart run build_runner build` to generate *.g.dart files.

part 'isar_models.g.dart';

@collection
class ActivityLocal {
  Id id = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  late String localId; // UUID generated locally

  String? cloudId; // Supabase UUID (null if never synced)
  late String groupingId;
  late String userId;

  late String type;

  late DateTime date;
  String? cycle;
  String? sector;

  String? visitedName;

  late String condition;

  bool isNewHome = false;
  bool prayerHeld = false;
  bool isExpansionCampaign = false;

  @Index()
  List<String>? teachers;
  String? purpose;
  int? numPersons;
  String? notes;

  String? templateId;
  String? customDataJson; // JSON string for Isar (Isar doesn't support Map natively)

  late String createdBy;
  String? updatedBy;

  late String syncStatus; // local, synced, pending, conflict

  String? syncHash;
  int version = 1;

  DateTime? createdAt;
  DateTime? updatedAt;
  DateTime? deletedAt;
}

@collection
class DiaryEntryLocal {
  Id id = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  late String localId;

  String? cloudId;
  late String userId;

  late String titleEncrypted; // AES encrypted title (stored as base64)
  late String contentEncrypted; // AES encrypted markdown content
  late String encryptionIv;
  late String encryptionTag;
  late String encryptionVersion;

  String? folderPath;

  @Index()
  List<String>? tags;

  late String syncStatus;

  bool backupEnabled = false;
  int version = 1;

  DateTime? createdAt;
  DateTime? updatedAt;
  DateTime? deletedAt;
}

@collection
class DiaryAudioLocal {
  Id id = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  late String localId;

  String? cloudId;
  late String userId;
  String? entryId; // FK to DiaryEntryLocal.localId

  String? localFilePath;
  String? audioUrl; // Supabase Storage URL
  int? durationSeconds;
  int? fileSizeBytes;

  late String mimeType;

  String? transcriptText;

  late String transcriptStatus; // none, recording, uploading, processing, transcribed, failed

  String? transcriptProvider;
  String? transcriptError;

  late String syncStatus;

  DateTime? createdAt;
  DateTime? updatedAt;
}

@collection
class SyncOperation {
  Id id = Isar.autoIncrement;

  late String entityType; // 'activity', 'diary_entry', 'diary_audio'
  late String entityLocalId;

  late String operation; // 'create', 'update', 'delete'

  @Index()
  late DateTime queuedAt;

  int retryCount = 0;
  String? lastError;

  late String status; // pending, in_progress, completed, failed
}
