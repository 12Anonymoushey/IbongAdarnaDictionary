import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum SoundChannel {
  logoAnimation,
  tap,
  scrolling,
  pilakNotification,
  notification,
  backgroundMusic,
}

class SoundEffectsService extends ChangeNotifier {
  SoundEffectsService._();

  static final SoundEffectsService instance = SoundEffectsService._();
  static final AudioContext _mixingAudioContext = AudioContextConfig(
    focus: AudioContextConfigFocus.mixWithOthers,
  ).build();

  static const Map<SoundChannel, String> _assets = {
    SoundChannel.logoAnimation: 'audio/sfx/birdsong_logo_animation.wav',
    SoundChannel.tap: 'audio/sfx/tap.wav',
    SoundChannel.scrolling: 'audio/sfx/swipe.wav',
    SoundChannel.pilakNotification: 'audio/sfx/recieve-pilak.mp3',
    SoundChannel.notification: 'audio/sfx/notification.mp3',
    SoundChannel.backgroundMusic: 'audio/music/bg_music.mp3',
  };

  static const Map<SoundChannel, double> _defaultVolumes = {
    SoundChannel.logoAnimation: 0.55,
    SoundChannel.tap: 0.35,
    SoundChannel.scrolling: 0.25,
    SoundChannel.pilakNotification: 0.55,
    SoundChannel.notification: 0.45,
    SoundChannel.backgroundMusic: 0.18,
  };

  AudioPlayer? _effectsPlayer;
  AudioPlayer? _notificationsPlayer;
  AudioPlayer? _musicPlayer;
  final Map<SoundChannel, bool> _enabled = {
    for (final channel in SoundChannel.values) channel: true,
  };
  final Map<SoundChannel, double> _volumes = {..._defaultVolumes};

  Future<void>? _initialization;
  bool _initialized = false;
  bool _audioUnavailable = false;
  bool _audioErrorReported = false;
  DateTime? _lastScrollEffectAt;

  bool isEnabled(SoundChannel channel) => _enabled[channel] ?? true;

  double volumeFor(SoundChannel channel) =>
      _volumes[channel] ?? _defaultVolumes[channel]!;

  Future<void> initialize() async {
    if (_initialized) return;
    final pending = _initialization ??= _loadSettings();
    try {
      await pending;
    } on Exception {
      _initialization = null;
      rethrow;
    }
  }

  Future<void> _loadSettings() async {
    final preferences = await SharedPreferences.getInstance();
    for (final channel in SoundChannel.values) {
      _enabled[channel] = preferences.getBool(_enabledKey(channel)) ?? true;
      _volumes[channel] =
          preferences.getDouble(_volumeKey(channel)) ??
          _defaultVolumes[channel]!;
    }
    _initialized = true;
    notifyListeners();
  }

  Future<void> setEnabled(SoundChannel channel, bool enabled) async {
    await initialize();
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setBool(_enabledKey(channel), enabled);
    if (!saved) {
      throw StateError('Hindi na-save ang sound setting.');
    }
    _enabled[channel] = enabled;
    notifyListeners();

    if (channel == SoundChannel.backgroundMusic) {
      if (enabled) {
        await startBackgroundMusic();
      } else {
        await _pauseBackgroundMusic();
      }
    } else if (!enabled) {
      await _stopChannelPlayer(channel);
    }
  }

  void updateVolume(SoundChannel channel, double volume) {
    final boundedVolume = volume.clamp(0.0, 1.0).toDouble();
    _volumes[channel] = boundedVolume;
    notifyListeners();
    final musicPlayer = _musicPlayer;
    if (channel == SoundChannel.backgroundMusic &&
        musicPlayer?.state == PlayerState.playing) {
      unawaited(_setMusicVolume(boundedVolume));
    }
  }

  Future<void> saveVolume(SoundChannel channel) async {
    await initialize();
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setDouble(
      _volumeKey(channel),
      volumeFor(channel),
    );
    if (!saved) {
      throw StateError('Hindi na-save ang lakas ng tunog.');
    }
  }

  Future<void> playLogoAnimation() => _playOneShot(SoundChannel.logoAnimation);

  Future<void> playTap() => _playOneShot(SoundChannel.tap);

  Future<void> playScroll() async {
    final now = DateTime.now();
    final lastPlayed = _lastScrollEffectAt;
    if (lastPlayed != null &&
        now.difference(lastPlayed) < const Duration(milliseconds: 240)) {
      return;
    }
    _lastScrollEffectAt = now;
    await _playOneShot(SoundChannel.scrolling);
  }

  Future<void> playNotification({required bool pilakReward}) => _playOneShot(
    pilakReward ? SoundChannel.pilakNotification : SoundChannel.notification,
  );

  Future<void> startBackgroundMusic() async {
    try {
      await initialize();
      if (_audioUnavailable || !isEnabled(SoundChannel.backgroundMusic)) {
        return;
      }
      final player = _musicPlayer ??= AudioPlayer();
      if (player.state == PlayerState.playing) return;
      await player.setReleaseMode(ReleaseMode.loop);
      await player.setVolume(volumeFor(SoundChannel.backgroundMusic));
      if (player.state == PlayerState.paused) {
        await player.resume();
      } else {
        await player.play(AssetSource(_assets[SoundChannel.backgroundMusic]!));
      }
    } on MissingPluginException catch (error, stackTrace) {
      _markAudioUnavailable(error, stackTrace, 'starting background music');
    } on Exception catch (error, stackTrace) {
      _reportAudioError(error, stackTrace, 'starting background music');
    }
  }

  Future<void> _pauseBackgroundMusic() async {
    final player = _musicPlayer;
    if (player == null || _audioUnavailable) return;
    try {
      await player.pause();
    } on MissingPluginException catch (error, stackTrace) {
      _markAudioUnavailable(error, stackTrace, 'pausing background music');
    } on Exception catch (error, stackTrace) {
      _reportAudioError(error, stackTrace, 'pausing background music');
    }
  }

  Future<void> _playOneShot(SoundChannel channel) async {
    if (_audioUnavailable) return;
    try {
      await initialize();
      if (!isEnabled(channel)) return;

      final player = _playerFor(channel);
      await player.setAudioContext(_mixingAudioContext);
      await player.setReleaseMode(ReleaseMode.stop);
      await player.stop();
      await player.setVolume(volumeFor(channel));
      await player.play(AssetSource(_assets[channel]!));
    } on MissingPluginException catch (error, stackTrace) {
      _markAudioUnavailable(error, stackTrace, 'playing ${channel.name}');
    } on Exception catch (error, stackTrace) {
      _reportAudioError(error, stackTrace, 'playing ${channel.name}');
    }
  }

  Future<void> _stopChannelPlayer(SoundChannel channel) async {
    if (_audioUnavailable) return;
    final player = _existingPlayerFor(channel);
    if (player == null) return;
    try {
      await player.stop();
    } on MissingPluginException catch (error, stackTrace) {
      _markAudioUnavailable(error, stackTrace, 'stopping ${channel.name}');
    } on Exception catch (error, stackTrace) {
      _reportAudioError(error, stackTrace, 'stopping ${channel.name}');
    }
  }

  Future<void> _setMusicVolume(double volume) async {
    final player = _musicPlayer;
    if (player == null || _audioUnavailable) return;
    try {
      await player.setVolume(volume);
    } on MissingPluginException catch (error, stackTrace) {
      _markAudioUnavailable(
        error,
        stackTrace,
        'adjusting background music volume',
      );
    } on Exception catch (error, stackTrace) {
      _reportAudioError(error, stackTrace, 'adjusting background music volume');
    }
  }

  AudioPlayer _playerFor(SoundChannel channel) {
    if (channel == SoundChannel.backgroundMusic) {
      return _musicPlayer ??= AudioPlayer();
    }
    if (channel == SoundChannel.pilakNotification ||
        channel == SoundChannel.notification) {
      return _notificationsPlayer ??= AudioPlayer();
    }
    return _effectsPlayer ??= AudioPlayer();
  }

  AudioPlayer? _existingPlayerFor(SoundChannel channel) {
    if (channel == SoundChannel.backgroundMusic) return _musicPlayer;
    if (channel == SoundChannel.pilakNotification ||
        channel == SoundChannel.notification) {
      return _notificationsPlayer;
    }
    return _effectsPlayer;
  }

  String _enabledKey(SoundChannel channel) => 'sound_${channel.name}_enabled';

  String _volumeKey(SoundChannel channel) => 'sound_${channel.name}_volume';

  void _reportAudioError(
    Exception error,
    StackTrace stackTrace,
    String operation,
  ) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'TalaAdarna sound effects',
        context: ErrorDescription('while $operation'),
      ),
    );
  }

  void _markAudioUnavailable(
    MissingPluginException error,
    StackTrace stackTrace,
    String operation,
  ) {
    _audioUnavailable = true;
    if (_audioErrorReported) return;
    _audioErrorReported = true;
    debugPrint(
      'Audio playback is unavailable while $operation: $error. '
      'Fully stop and restart the app to register the audio plugin.',
    );
    debugPrintStack(stackTrace: stackTrace);
  }
}
