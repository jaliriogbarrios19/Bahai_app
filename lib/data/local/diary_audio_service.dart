import 'package:isar/isar.dart';
import 'isar_models/isar_models.dart';
import '../../domain/entities/diary_entry.dart';

class DiaryAudioService {
  final Isar _isar;

  DiaryAudioService(this._isar);

  Future<List<DiaryAudio>> getAudioForEntry(String entryId) async {
    final locals = await _isar.diaryAudioLocals
        .filter()
        .entryIdEqualTo(entryId)
        .findAll();

    return locals.map((l) => DiaryAudio(
      id: l.localId,
      entryId: l.entryId,
      userId: l.userId,
      audioUrl: l.audioUrl,
      durationSeconds: l.durationSeconds,
      fileSizeBytes: l.fileSizeBytes,
      mimeType: l.mimeType,
      transcriptText: l.transcriptText,
      transcriptStatus: l.transcriptStatus,
      transcriptProvider: l.transcriptProvider,
      transcriptError: l.transcriptError,
      syncStatus: l.syncStatus,
      localFilePath: l.localFilePath,
      createdAt: l.createdAt,
      updatedAt: l.updatedAt,
    )).toList();
  }

  Future<DiaryAudio> saveAudio(DiaryAudio audio, String userId) async {
    final localId = 'audio_${DateTime.now().millisecondsSinceEpoch}_$userId';

    final local = DiaryAudioLocal()
      ..localId = localId
      ..userId = userId
      ..entryId = audio.entryId
      ..localFilePath = audio.localFilePath
      ..audioUrl = audio.audioUrl
      ..durationSeconds = audio.durationSeconds
      ..fileSizeBytes = audio.fileSizeBytes
      ..mimeType = audio.mimeType
      ..transcriptText = audio.transcriptText
      ..transcriptStatus = audio.transcriptStatus
      ..transcriptProvider = audio.transcriptProvider
      ..transcriptError = audio.transcriptError
      ..syncStatus = audio.syncStatus
      ..createdAt = DateTime.now()
      ..updatedAt = DateTime.now();

    await _isar.writeTxn(() async {
      await _isar.diaryAudioLocals.put(local);
    });

    return audio.copyWith(id: localId);
  }

  Future<DiaryAudio> updateTranscript({
    required String audioId,
    required String transcriptText,
    required String status,
    String? provider,
    String? error,
  }) async {
    final local = await _isar.diaryAudioLocals
        .filter()
        .localIdEqualTo(audioId)
        .findFirst();

    if (local == null) throw Exception('Audio not found');

    await _isar.writeTxn(() async {
      local.transcriptText = transcriptText;
      local.transcriptStatus = status;
      local.transcriptProvider = provider;
      local.transcriptError = error;
      local.updatedAt = DateTime.now();
      await _isar.diaryAudioLocals.put(local);
    });

    return DiaryAudio(
      id: local.localId,
      entryId: local.entryId,
      userId: local.userId,
      audioUrl: local.audioUrl,
      durationSeconds: local.durationSeconds,
      fileSizeBytes: local.fileSizeBytes,
      mimeType: local.mimeType,
      transcriptText: transcriptText,
      transcriptStatus: status,
      transcriptProvider: provider,
      transcriptError: error,
      syncStatus: local.syncStatus,
      localFilePath: local.localFilePath,
      createdAt: local.createdAt,
      updatedAt: local.updatedAt,
    );
  }

  Future<void> deleteAudio(String audioId) async {
    await _isar.writeTxn(() async {
      await _isar.diaryAudioLocals
          .filter()
          .localIdEqualTo(audioId)
          .deleteFirst();
    });
  }
}