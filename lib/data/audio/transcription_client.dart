import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:dio/dio.dart';
import '../../../core/config/app_config.dart';
import '../../../core/logging/app_logger.dart';

class TranscriptionClient {
  final SupabaseClient _supabase;
  final Dio _dio;
  final AppLogger _logger;

  TranscriptionClient(this._supabase, this._dio, this._logger);

  /// Upload audio file to Supabase Storage and return the URL.
  Future<String> uploadAudio(String filePath, String userId) async {
    final file = File(filePath);
    if (!await file.exists()) throw Exception('Audio file not found');

    final fileName = 'audio/$userId/${DateTime.now().millisecondsSinceEpoch}.m4a';
    final bytes = await file.readAsBytes();

    await _supabase.storage.from('diary_audio').uploadBinary(
      fileName,
      bytes,
      fileOptions: const FileOptions(contentType: 'audio/mp4'),
    );

    final url = _supabase.storage.from('diary_audio').getPublicUrl(fileName);
    _logger.i('Audio uploaded: $url');
    return url;
  }

  /// Call the transcribe Edge Function.
  Future<String> transcribe({
    required String audioUrl,
    required String provider,
    required String apiKeyId,
  }) async {
    final session = _supabase.auth.currentSession;
    if (session == null) throw Exception('Not authenticated');

    final response = await _dio.post(
      '${AppConfig.supabaseUrl}/functions/v1/transcribe',
      options: Options(headers: {
        'Authorization': 'Bearer ${session.accessToken}',
        'Content-Type': 'application/json',
      }),
      data: {
        'audioUrl': audioUrl,
        'provider': provider,
        'apiKeyId': apiKeyId,
      },
    );

    if (response.statusCode == 200) {
      final data = response.data as Map<String, dynamic>;
      return data['transcript'] as String? ?? '';
    }
    throw Exception('Transcription failed: ${response.statusMessage}');
  }

  /// Full pipeline: upload → transcribe → return transcript.
  Future<String> processAudio({
    required String filePath,
    required String userId,
    required String provider,
    required String apiKeyId,
  }) async {
    final audioUrl = await uploadAudio(filePath, userId);
    return transcribe(audioUrl: audioUrl, provider: provider, apiKeyId: apiKeyId);
  }
}
