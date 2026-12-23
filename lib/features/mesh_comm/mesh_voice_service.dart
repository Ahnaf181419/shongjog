import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import 'mesh_service.dart';

/// Handles voice recording and playback for mesh voice messages.
///
/// Recording: captures audio as .m4a, returns the temp file path.
/// Sending: hands the file path to [meshService.sendVoiceMessage].
class MeshVoiceService {
  /// Hard cap so a forgotten recording can't fill the temp dir. The `record`
  /// package's RecordConfig has no duration option, so a Timer enforces it.
  static const maxRecordingDuration = Duration(seconds: 60);

  final AudioRecorder _recorder = AudioRecorder();
  bool _isRecording = false;
  bool get isRecording => _isRecording;
  Timer? _autoStopTimer;

  /// Who the current recording is for (null = every connected peer). Fixed
  /// when recording starts, so the 60 s auto-stop cannot send a private
  /// voice note to everyone.
  String? _target;

  /// Check if microphone permission is available.
  Future<bool> hasPermission() async {
    return _recorder.hasPermission();
  }

  /// Start recording audio. Returns when recording begins.
  ///
  /// If [targetEndpointId] is given, only that peer receives the recording.
  /// Recording auto-stops (and sends) after [maxRecordingDuration];
  /// [onAutoStop] lets the calling screen sync its recording indicator and
  /// says whether the recording was actually sent.
  Future<bool> startRecording({
    String? targetEndpointId,
    void Function(bool sent)? onAutoStop,
  }) async {
    if (_isRecording) return false;

    final hasPerm = await hasPermission();
    if (!hasPerm) {
      debugPrint('MeshVoiceService: no microphone permission');
      return false;
    }

    // Get a temp directory for the recording.
    final dir = await getTemporaryDirectory();
    final filePath =
        '${dir.path}/mesh_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';

    await _recorder.start(
      RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 64000,
        sampleRate: 44100,
      ),
      path: filePath,
    );

    _isRecording = true;
    _target = targetEndpointId;
    _autoStopTimer = Timer(maxRecordingDuration, () async {
      if (_isRecording) {
        onAutoStop?.call(await stopRecordingAndSend());
      }
    });
    return true;
  }

  /// Stop recording and send it to the target given to [startRecording].
  /// Returns true only if at least one peer was sent the file.
  Future<bool> stopRecordingAndSend() async {
    if (!_isRecording) return false;

    _autoStopTimer?.cancel();
    final path = await _recorder.stop();
    _isRecording = false;

    if (path == null) return false;
    return await meshService.sendVoiceMessage(path,
            targetEndpointId: _target) !=
        null;
  }

  /// Stop recording without sending (e.g., user cancelled).
  Future<void> stopRecording() async {
    if (!_isRecording) return;
    _autoStopTimer?.cancel();
    final path = await _recorder.stop();
    _isRecording = false;

    // Clean up the file if not sent.
    if (path != null) {
      try {
        await File(path).delete();
      } catch (_) {}
    }
  }

  void dispose() {
    _autoStopTimer?.cancel();
    _recorder.dispose();
  }
}

final meshVoiceService = MeshVoiceService();





