import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

class DeliveryAudioException implements Exception {
  const DeliveryAudioException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Platform boundary of the voice-instruction recorder/player.
/// Tests substitute this with an in-memory backend — no plugin channels.
abstract class DeliveryAudioBackend {
  Future<bool> ensurePermission();
  Future<String> start();
  Future<void> stop();
  Future<void> cancel();
  Future<Uint8List> read(String path);
  Future<void> play(String source, {required bool local});
  Future<void> pause();
  Future<void> dispose();
}

class PluginDeliveryAudioBackend implements DeliveryAudioBackend {
  AudioRecorder? _recorder;
  AudioPlayer? _player;
  String? _path;

  @override
  Future<bool> ensurePermission() async {
    try {
      final status = await Permission.microphone.request();
      return status.isGranted || status.isLimited;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String> start() async {
    _recorder ??= AudioRecorder();
    if (!await _recorder!.hasPermission()) {
      throw const DeliveryAudioException(
        'Microphone permission is required to record a delivery instruction.',
      );
    }
    final dir = await getTemporaryDirectory();
    _path =
        '${dir.path}/oxro_voice_${DateTime.now().microsecondsSinceEpoch}.m4a';
    await _recorder!.start(
      const RecordConfig(encoder: AudioEncoder.aacLc),
      path: _path!,
    );
    return _path!;
  }

  @override
  Future<void> stop() async {
    final path = await _recorder?.stop();
    if (path != null) _path = path;
  }

  @override
  Future<void> cancel() async {
    await _recorder?.cancel();
    _path = null;
  }

  @override
  Future<Uint8List> read(String path) => File(path).readAsBytes();

  @override
  Future<void> play(String source, {required bool local}) async {
    _player ??= AudioPlayer();
    await _player!.stop();
    await _player!.play(local ? DeviceFileSource(source) : UrlSource(source));
  }

  @override
  Future<void> pause() async {
    await _player?.pause();
  }

  @override
  Future<void> dispose() async {
    await _recorder?.dispose();
    await _player?.dispose();
    _recorder = null;
    _player = null;
  }
}

class DeliveryAudioService {
  DeliveryAudioService._();

  static final instance = DeliveryAudioService._();

  /// Test seam: set to an in-memory backend before pumping a widget.
  static DeliveryAudioBackend? backendOverride;

  final ValueNotifier<int> elapsedSeconds = ValueNotifier<int>(0);
  final ValueNotifier<bool> recording = ValueNotifier<bool>(false);
  final ValueNotifier<bool> playing = ValueNotifier<bool>(false);

  DeliveryAudioBackend? _plugin;
  Timer? _timer;
  String? localPath;

  DeliveryAudioBackend get _backend =>
      backendOverride ?? (_plugin ??= PluginDeliveryAudioBackend());

  Future<void> startRecording() async {
    if (recording.value) return;
    final granted = await _backend.ensurePermission();
    if (!granted) {
      throw const DeliveryAudioException(
        'Microphone permission is required to record a delivery instruction.',
      );
    }
    try {
      localPath = await _backend.start();
    } on DeliveryAudioException {
      rethrow;
    } catch (_) {
      throw const DeliveryAudioException(
        'Could not start recording. Please try again.',
      );
    }
    elapsedSeconds.value = 0;
    recording.value = true;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      elapsedSeconds.value++;
    });
  }

  Future<int> stopRecording() async {
    _timer?.cancel();
    _timer = null;
    recording.value = false;
    try {
      await _backend.stop();
    } catch (_) {
      throw const DeliveryAudioException(
        'Could not save the recording. Please try again.',
      );
    }
    return elapsedSeconds.value;
  }

  Future<void> discardRecording() async {
    _timer?.cancel();
    _timer = null;
    recording.value = false;
    playing.value = false;
    elapsedSeconds.value = 0;
    localPath = null;
    try {
      await _backend.cancel();
    } catch (_) {}
  }

  Future<Uint8List> readRecording() async {
    final path = localPath;
    if (path == null) {
      throw const DeliveryAudioException('Recording is no longer available.');
    }
    try {
      return await _backend.read(path);
    } catch (_) {
      throw const DeliveryAudioException(
        'Could not read the recording. Please record again.',
      );
    }
  }

  Future<void> playLocal() async {
    final path = localPath;
    if (path == null) {
      throw const DeliveryAudioException('Recording is no longer available.');
    }
    try {
      await _backend.play(path, local: true);
      playing.value = true;
    } catch (_) {
      throw const DeliveryAudioException('Could not play the recording.');
    }
  }

  Future<void> playUrl(String url) async {
    if (url.trim().isEmpty) {
      throw const DeliveryAudioException('Audio is no longer available.');
    }
    try {
      await _backend.play(url, local: false);
      playing.value = true;
    } catch (_) {
      throw const DeliveryAudioException(
        'Could not play the voice instruction. It may have expired.',
      );
    }
  }

  Future<void> pausePlayback() async {
    try {
      await _backend.pause();
    } catch (_) {
    } finally {
      playing.value = false;
    }
  }

  Future<void> dispose() async {
    _timer?.cancel();
    _timer = null;
    recording.value = false;
    playing.value = false;
    localPath = null;
    await _backend.dispose();
    elapsedSeconds.dispose();
    recording.dispose();
    playing.dispose();
  }
}

String formatAudioDuration(int seconds) {
  final m = seconds ~/ 60, s = seconds % 60;
  return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}
