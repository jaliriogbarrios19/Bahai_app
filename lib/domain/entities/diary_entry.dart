import 'package:freezed_annotation/freezed_annotation.dart';

part 'diary_entry.freezed.dart';
part 'diary_entry.g.dart';

@freezed
class DiaryEntry with _$DiaryEntry {
  const factory DiaryEntry({
    String? id,
    @JsonKey(name: 'user_id') required String userId,
    required String title,
    required String content,           // Decrypted markdown content
    @JsonKey(name: 'folder_path') @Default('General') String folderPath,
    @Default([]) List<String> tags,
    @JsonKey(name: 'encryption_version') @Default('v1_aes256_gcm') String encryptionVersion,
    @JsonKey(name: 'encryption_iv') String? encryptionIv,
    @JsonKey(name: 'encryption_tag') String? encryptionTag,
    @JsonKey(name: 'sync_status') @Default('local') String syncStatus,
    @JsonKey(name: 'local_id') String? localId,
    @JsonKey(name: 'backup_enabled') @Default(false) bool backupEnabled,
    @Default(1) int version,
    @JsonKey(name: 'created_at') DateTime? createdAt,
    @JsonKey(name: 'updated_at') DateTime? updatedAt,
    @JsonKey(name: 'deleted_at') DateTime? deletedAt,
    // Transient (not persisted locally, only for UI state)
    @JsonKey(includeFromJson: false, includeToJson: false) @Default(false) bool isEncrypted,
    @JsonKey(includeFromJson: false, includeToJson: false) List<String>? linkedAudioIds,
  }) = _DiaryEntry;

  factory DiaryEntry.fromJson(Map<String, dynamic> json) =>
      _$DiaryEntryFromJson(json);
}

@freezed
class DiaryAudio with _$DiaryAudio {
  const factory DiaryAudio({
    String? id,
    @JsonKey(name: 'entry_id') String? entryId,
    @JsonKey(name: 'user_id') required String userId,
    @JsonKey(name: 'audio_url') String? audioUrl,
    @JsonKey(name: 'duration_seconds') int? durationSeconds,
    @JsonKey(name: 'file_size_bytes') int? fileSizeBytes,
    @JsonKey(name: 'mime_type') @Default('audio/mp4') String mimeType,
    @JsonKey(name: 'transcript_text') String? transcriptText,
    @JsonKey(name: 'transcript_status') @Default('none') String transcriptStatus,
    @JsonKey(name: 'transcript_provider') String? transcriptProvider,
    @JsonKey(name: 'transcript_error') String? transcriptError,
    @JsonKey(name: 'sync_status') @Default('local') String syncStatus,
    @JsonKey(name: 'local_id') String? localId,
    @JsonKey(name: 'created_at') DateTime? createdAt,
    @JsonKey(name: 'updated_at') DateTime? updatedAt,
    // Local-only fields
    @JsonKey(includeFromJson: false, includeToJson: false) String? localFilePath,
  }) = _DiaryAudio;

  factory DiaryAudio.fromJson(Map<String, dynamic> json) =>
      _$DiaryAudioFromJson(json);
}

@freezed
class DiaryTemplate with _$DiaryTemplate {
  const factory DiaryTemplate({
    String? id,
    @JsonKey(name: 'grouping_id') String? groupingId,
    required String name,
    String? description,
    @JsonKey(name: 'content_template') required String contentTemplate,
    @Default([]) List<String> tags,
    @JsonKey(name: 'created_by') String? createdBy,
    @JsonKey(name: 'is_public') @Default(false) bool isPublic,
  }) = _DiaryTemplate;

  factory DiaryTemplate.fromJson(Map<String, dynamic> json) =>
      _$DiaryTemplateFromJson(json);
}
