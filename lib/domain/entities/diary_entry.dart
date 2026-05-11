import 'package:freezed_annotation/freezed_annotation.dart';

part 'diary_entry.freezed.dart';
part 'diary_entry.g.dart';

@freezed
class DiaryEntry with _$DiaryEntry {
  const factory DiaryEntry({
    String? id,
    required String userId,
    required String title,
    required String content,           // Decrypted markdown content
    @Default('General') String folderPath,
    @Default([]) List<String> tags,
    @Default('v1_aes256_gcm') String encryptionVersion,
    String? encryptionIv,
    String? encryptionTag,
    @Default('local') String syncStatus,
    String? localId,
    @Default(1) int version,
    @Default(false) bool backupEnabled,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? deletedAt,
    // Transient (not persisted locally, only for UI state)
    @Default(false) bool isEncrypted,
    List<String>? linkedAudioIds,
  }) = _DiaryEntry;

  factory DiaryEntry.fromJson(Map<String, dynamic> json) =>
      _$DiaryEntryFromJson(json);
}

@freezed
class DiaryAudio with _$DiaryAudio {
  const factory DiaryAudio({
    String? id,
    String? entryId,
    required String userId,
    String? audioUrl,
    int? durationSeconds,
    int? fileSizeBytes,
    @Default('audio/mp4') String mimeType,
    String? transcriptText,
    @Default('none') String transcriptStatus,
    String? transcriptProvider,
    String? transcriptError,
    @Default('local') String syncStatus,
    String? localId,
    DateTime? createdAt,
    DateTime? updatedAt,
    // Local-only fields
    String? localFilePath,
  }) = _DiaryAudio;

  factory DiaryAudio.fromJson(Map<String, dynamic> json) =>
      _$DiaryAudioFromJson(json);
}

@freezed
class DiaryTemplate with _$DiaryTemplate {
  const factory DiaryTemplate({
    String? id,
    String? groupingId,
    required String name,
    String? description,
    required String contentTemplate,
    @Default([]) List<String> tags,
    String? createdBy,
    @Default(false) bool isPublic,
  }) = _DiaryTemplate;

  factory DiaryTemplate.fromJson(Map<String, dynamic> json) =>
      _$DiaryTemplateFromJson(json);
}
