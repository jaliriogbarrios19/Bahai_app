import 'dart:async';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:just_audio/just_audio.dart';
import '../../../core/config/app_config.dart';

class AudioRecorderService {
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();

  /// Start recording to a temp file. Returns the file path.
  Future<String> startRecording() async {
    if (await _recorder.hasPermission() != true) {
      throw Exception('Permiso de micrófono denegado');
    }

    final dir = await getApplicationDocumentsDirectory();
    final audioDir = Directory('${dir.path}/audio');
    if (!await audioDir.exists()) await audioDir.create(recursive: true);

    final path = '${audioDir.path}/rec_${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: AppConfig.audioBitRate,
          sampleRate: AppConfig.audioSampleRate,
        ),
      path: path,
    );
    return path;
  }

  /// Stop recording. Returns the file path and duration.
  Future<({String path, int durationSeconds})> stopRecording() async {
    final path = await _recorder.stop();

    int duration = 0;
    if (path != null) {
      final file = File(path);
      if (await file.exists()) {
        final info = await file.stat();
        // Estimate duration from file size: ~16KB/sec for AAC at 64kbps
        duration = (info.size ~/ 16000).toInt();
      }
    }
    return (path: path ?? '', durationSeconds: duration);
  }

  /// Get the current recording state.
  Stream<RecordState> get onStateChange => _recorder.onStateChanged();

  /// Play a recorded audio file.
  Future<void> playAudio(String filePath) async {
    await _player.stop();
    await _player.setFilePath(filePath);
    await _player.play();
  }

  /// Stop playback.
  Future<void> stopPlayback() async {
    await _player.stop();
  }

  /// Stream of player state for UI.
  Stream<PlayerState> get playerState => _player.playerStateStream;

  /// Get duration of a recorded file.
  Future<Duration> getFileDuration(String filePath) async {
    try {
      return await _player.setFilePath(filePath) ?? Duration.zero;
    } catch (_) {
      return Duration.zero;
    }
  }

  /// Delete a recorded audio file.
  Future<void> deleteRecording(String filePath) async {
    await _player.stop();
    final file = File(filePath);
    if (await file.exists()) await file.delete();
  }

  void dispose() {
    _recorder.dispose();
    _player.dispose();
  }
}
