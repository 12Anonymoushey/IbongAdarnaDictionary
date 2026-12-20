import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

class SpeechService {
  SpeechService._();

  static final SpeechService instance = SpeechService._();
  static final AudioContext _mixingAudioContext = AudioContextConfig(
    focus: AudioContextConfigFocus.mixWithOthers,
  ).build();
  AudioPlayer? _audioPlayer;
  final FlutterTts _flutterTts = FlutterTts();
  bool _audioUnavailable = false;

  Future<void> speak(
    String text, {
    String? localAudioPath,
    String? audioUrl,
  }) async {
    final trimmedText = text.trim();
    if (trimmedText.isEmpty) return;

    final audioPath = localAudioPath?.trim() ?? '';
    if (!kIsWeb && audioPath.isNotEmpty && _cachedFileExists(audioPath)) {
      if (await _playUploadedAudio(DeviceFileSource(audioPath))) return;
    }

    final uploadedAudioUrl = audioUrl?.trim() ?? '';
    if (uploadedAudioUrl.isNotEmpty &&
        await _playUploadedAudio(UrlSource(uploadedAudioUrl))) {
      return;
    }

    try {
      await _flutterTts.setLanguage('fil-PH');
      await _flutterTts.speak(trimmedText);
    } on PlatformException catch (error) {
      throw SpeechException(
        error.message ?? 'Hindi magamit ang makinang pambigkas. Suriin ang mga pagtatakda ng bigkas sa iyong aparato.',
      );
    } on MissingPluginException {
      throw const SpeechException(
        'Hindi magamit ang makinang pambigkas sa aparatong ito.',
      );
    } on Exception catch (error) {
      throw SpeechException(error.toString());
    }
  }

  Future<bool> _playUploadedAudio(Source source) async {
    if (_audioUnavailable) return false;

    final player = _audioPlayer ??= AudioPlayer();
    try {
      await player.setAudioContext(_mixingAudioContext);
      await player.setReleaseMode(ReleaseMode.stop);
      await player.stop();
    } on MissingPluginException {
      _audioUnavailable = true;
      return false;
    } on Exception {
      return false;
    }

    try {
      await _flutterTts.stop();
    } on MissingPluginException {
      // Some platforms can play uploaded audio without a TTS plugin.
    } on Exception catch (error) {
      debugPrint('Could not stop TTS before uploaded audio playback: $error');
    }

    try {
      await player.play(source);
      return true;
    } on MissingPluginException {
      _audioUnavailable = true;
      return false;
    } on Exception {
      return false;
    }
  }

  bool _cachedFileExists(String path) {
    try {
      return File(path).existsSync();
    } on FileSystemException {
      return false;
    }
  }

  Future<void> stop() async {
    final player = _audioPlayer;
    if (player != null && !_audioUnavailable) {
      try {
        await player.stop();
      } on MissingPluginException {
        _audioUnavailable = true;
      }
    }
    try {
      await _flutterTts.stop();
    } on MissingPluginException {
      // TTS may not be installed on platforms that still support audio files.
    }
  }
}

class SpeechException implements Exception {
  const SpeechException(this.message);

  final String message;

  @override
  String toString() => message;
}
