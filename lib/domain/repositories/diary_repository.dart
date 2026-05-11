import '../entities/diary_entry.dart';

abstract class DiaryRepository {
  // ── Local operations (encrypted) ──

  /// Get all diary entries for the current user from local DB.
  Future<List<DiaryEntry>> getLocalEntries({
    String? folderPath,
    List<String>? tags,
    String? searchQuery,
  });

  /// Get a single diary entry by ID (decrypted).
  Future<DiaryEntry?> getEntry(String entryId);

  /// Create a new diary entry (encrypts before storing).
  Future<DiaryEntry> createEntry(DiaryEntry entry);

  /// Update an existing diary entry (re-encrypts).
  Future<DiaryEntry> updateEntry(DiaryEntry entry);

  /// Soft-delete a diary entry.
  Future<void> deleteEntry(String entryId);

  /// Get all unique folder paths for the user.
  Future<List<String>> getFolders();

  /// Get all unique tags for the user.
  Future<List<String>> getAllTags();

  // ── Cloud backup (optional, encrypted) ──

  /// Enable cloud backup for this entry.
  Future<void> enableCloudBackup(String entryId);

  /// Disable cloud backup for this entry.
  Future<void> disableCloudBackup(String entryId);

  /// Sync all backup-enabled entries to Supabase.
  Future<void> syncToCloud();

  /// Export all diary entries as a decrypted JSON file.
  Future<String> exportDiary({required String password});

  /// Import diary entries from a JSON file.
  Future<int> importDiary({
    required String filePath,
    required String password,
  });

  // ── Audio ──

  /// Get all audio recordings for an entry.
  Future<List<DiaryAudio>> getAudioForEntry(String entryId);

  /// Save a new audio recording.
  Future<DiaryAudio> saveAudio(DiaryAudio audio);

  /// Update audio transcript status.
  Future<DiaryAudio> updateAudioTranscript({
    required String audioId,
    required String transcriptText,
    required String status,
    String? provider,
    String? error,
  });

  /// Delete an audio recording.
  Future<void> deleteAudio(String audioId);

  // ── Templates ──

  /// Get available diary templates.
  Future<List<DiaryTemplate>> getTemplates({String? groupingId});
}
