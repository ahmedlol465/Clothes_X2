import 'package:flutter/services.dart';

/// Dictation through the platform speech recogniser.
///
/// There is no plugin and no model in the app: Android's own recogniser opens,
/// listens in whatever language it detects - Arabic, English or a mix - and
/// hands back one transcript. A device without a recogniser returns null rather
/// than throwing, so the microphone button can hide itself.
class SpeechInput {
  const SpeechInput._();

  static const MethodChannel _channel = MethodChannel('smartwardrobe/speech');

  /// Opens the recogniser and resolves with the transcript, or null when the
  /// user cancelled or the device cannot listen.
  static Future<String?> listen() async {
    try {
      final text = await _channel.invokeMethod<String>('listen');
      final trimmed = text?.trim();
      return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    } on MissingPluginException {
      return null;
    } on PlatformException catch (e) {
      throw SpeechInputException(e.message ?? 'The microphone is unavailable.');
    }
  }
}

class SpeechInputException implements Exception {
  SpeechInputException(this.message);

  final String message;

  @override
  String toString() => message;
}
