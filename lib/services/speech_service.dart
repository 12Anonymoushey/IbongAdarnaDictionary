import 'dart:io';

import 'package:flutter/services.dart';

class SpeechService {
  SpeechService._();

  static final SpeechService instance = SpeechService._();
  static const MethodChannel _channel = MethodChannel('dictionary/speech');

  Future<void> speak(String text) async {
    if (!Platform.isAndroid) return;
    final trimmedText = text.trim();
    if (trimmedText.isEmpty) return;
    try {
      final accepted = await _channel.invokeMethod<bool>('speak', {
        'text': trimmedText,
      });
      if (accepted != true) {
        throw const SpeechException(
          'Hindi tinanggap ng makinang pambigkas ang salita.',
        );
      }
    } on PlatformException catch (error) {
      throw SpeechException(
        error.message ?? 'Hindi magamit ang makinang pambigkas. Suriin ang mga pagtatakda ng bigkas sa iyong aparato.',
      );
    } on MissingPluginException {
      throw const SpeechException(
        'Hindi magamit ang makinang pambigkas sa aparatong ito.',
      );
    }
  }

  Future<void> stop() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('stop');
    } on PlatformException catch (error) {
      throw SpeechException(error.message ?? 'Hindi mapahinto ang pagbikas.');
    } on MissingPluginException {
      throw const SpeechException(
        'Hindi magamit ang makinang pambigkas sa aparatong ito.',
      );
    }
  }
}

class SpeechException implements Exception {
  const SpeechException(this.message);

  final String message;

  @override
  String toString() => message;
}
