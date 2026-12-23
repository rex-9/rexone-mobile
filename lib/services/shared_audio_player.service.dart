// lib/services/shared_audio_player.service.dart
import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

/// Process-wide owner for the single [AudioPlayer] instance permitted by
/// `just_audio_background`.
///
/// `JustAudioBackground.init(...)` enforces a single-player platform invariant
/// and throws `PlatformException(just_audio_background supports only a single
/// player instance)` whenever a second [AudioPlayer] loads audio while another
/// instance has not been disposed. Every feature must acquire the shared player
/// through [SharedAudioPlayer.instance] instead of constructing `AudioPlayer()`.
class SharedAudioPlayer {
  SharedAudioPlayer._({
    AudioPlayer Function()? playerFactory,
    Future<void> Function()? sessionConfigurator,
  }) : _playerFactory = playerFactory,
       _sessionConfigurator = sessionConfigurator;

  static SharedAudioPlayer _instance = SharedAudioPlayer._();

  /// Canonical process-wide shared audio player coordinator.
  static SharedAudioPlayer get instance => _instance;

  final AudioPlayer Function()? _playerFactory;
  final Future<void> Function()? _sessionConfigurator;
  AudioPlayer? _player;
  String? _currentOwnerId;
  VoidCallback? _onRevoked;
  Future<void>? _activeOperation;

  /// Identifier of the caller that currently owns the shared player, or `null`
  /// when idle.
  String? get currentOwnerId => _currentOwnerId;

  /// Returns `true` when [ownerId] currently holds exclusive ownership.
  bool isOwner(String ownerId) => _currentOwnerId == ownerId;

  /// Returns the shared [AudioPlayer] synchronously only when [ownerId] is the
  /// active owner; otherwise returns `null`.
  AudioPlayer? playerFor(String ownerId) =>
      _currentOwnerId == ownerId ? _player : null;

  /// Acquires exclusive ownership of the process-wide [AudioPlayer].
  ///
  /// Concurrent calls are serialized so two callers never race during handoff.
  /// When another owner holds the player, its [onRevoked] callback runs so it
  /// can detach stream subscriptions and sync UI state, and the player stops
  /// cleanly before being handed to [ownerId].
  Future<AudioPlayer> acquire({
    required String ownerId,
    VoidCallback? onRevoked,
  }) {
    return _serialized(() async {
      final player = _ensurePlayer();

      if (_currentOwnerId == ownerId) {
        if (onRevoked != null) {
          _onRevoked = onRevoked;
        }
        return player;
      }

      final previousOwner = _currentOwnerId;
      final previousRevoked = _onRevoked;

      _currentOwnerId = ownerId;
      _onRevoked = onRevoked;

      if (previousOwner != null) {
        _invokeSafely(previousRevoked);
        await _stopAndReset(player);
      } else if (_isPlayerPlaying(player)) {
        await _stopAndReset(player);
      }

      return player;
    });
  }

  /// Configures the platform audio session for media playback so iOS routes
  /// audio cleanly through the loudspeaker (for example after mic capture).
  Future<void> configurePlaybackSession() async {
    if (_sessionConfigurator != null) {
      await _sessionConfigurator();
      return;
    }
    if (_playerFactory != null) return;
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      await session.setActive(true);
    } catch (error) {
      debugPrint(
        '[SharedAudioPlayer] AudioSession configure skipped: $error',
      );
    }
  }

  /// Releases ownership when [ownerId] is still the active owner.
  ///
  /// When a newer owner has already taken over, this call is a no-op and never
  /// disrupts the newer owner's playback.
  Future<void> release(String ownerId, {bool stop = true}) {
    return _serialized(() async {
      if (_currentOwnerId != ownerId) return;
      _currentOwnerId = null;
      _onRevoked = null;
      final player = _player;
      if (player == null) return;
      if (stop) {
        await _stopAndReset(player);
      } else {
        await _resetPlaybackSpeed(player);
      }
    });
  }

  /// Builds a `just_audio_background`-compatible local file [AudioSource]
  /// carrying a required [MediaItem] tag.
  static AudioSource taggedFileSource(
    String path, {
    required String id,
    required String title,
    String? artist,
    String? album,
    Uri? artUri,
    Duration? duration,
  }) {
    return AudioSource.file(
      path,
      tag: MediaItem(
        id: id,
        title: title,
        artist: artist,
        album: album,
        artUri: artUri,
        duration: duration,
      ),
    );
  }

  /// Builds a `just_audio_background`-compatible URI [AudioSource] carrying a
  /// required [MediaItem] tag.
  static AudioSource taggedUriSource(
    Uri uri, {
    required String id,
    required String title,
    Map<String, String>? headers,
    String? artist,
    String? album,
    Uri? artUri,
    Duration? duration,
  }) {
    return AudioSource.uri(
      uri,
      headers: (headers == null || headers.isEmpty) ? null : headers,
      tag: MediaItem(
        id: id,
        title: title,
        artist: artist,
        album: album,
        artUri: artUri,
        duration: duration,
      ),
    );
  }

  /// Resets the singleton for isolated unit tests and optionally injects a
  /// custom [AudioPlayer] factory.
  @visibleForTesting
  static Future<void> resetForTesting({
    AudioPlayer Function()? playerFactory,
    Future<void> Function()? sessionConfigurator,
    bool disposeExisting = false,
  }) async {
    final previous = _instance;
    final pending = previous._activeOperation;
    if (pending != null) {
      await pending;
    }
    final previousPlayer = previous._player;
    previous._currentOwnerId = null;
    previous._onRevoked = null;
    previous._player = null;
    _instance = SharedAudioPlayer._(
      playerFactory: playerFactory,
      sessionConfigurator: sessionConfigurator,
    );
    if (disposeExisting && previousPlayer != null) {
      try {
        await previousPlayer.dispose();
      } catch (_) {}
    }
  }

  AudioPlayer _ensurePlayer() {
    return _player ??= (_playerFactory?.call() ?? _createDefaultPlayer());
  }

  static AudioPlayer _createDefaultPlayer() {
    return AudioPlayer(
      audioLoadConfiguration: const AudioLoadConfiguration(
        androidLoadControl: AndroidLoadControl(
          minBufferDuration: Duration(seconds: 30),
          maxBufferDuration: Duration(seconds: 120),
          bufferForPlaybackDuration: Duration(milliseconds: 1000),
          bufferForPlaybackAfterRebufferDuration: Duration(seconds: 2),
          backBufferDuration: Duration(minutes: 5),
          prioritizeTimeOverSizeThresholds: true,
        ),
        darwinLoadControl: DarwinLoadControl(
          automaticallyWaitsToMinimizeStalling: true,
        ),
      ),
    );
  }

  Future<T> _serialized<T>(Future<T> Function() action) async {
    final previous = _activeOperation;
    final current = Completer<void>();
    _activeOperation = current.future;
    if (previous != null) {
      await previous;
    }
    try {
      return await action();
    } finally {
      if (identical(_activeOperation, current.future)) {
        _activeOperation = null;
      }
      current.complete();
    }
  }

  bool _isPlayerPlaying(AudioPlayer player) {
    try {
      return player.playing;
    } catch (_) {
      return false;
    }
  }

  Future<void> _stopAndReset(AudioPlayer player) async {
    try {
      await player.stop();
    } catch (_) {}
    await _resetPlaybackSpeed(player);
  }

  Future<void> _resetPlaybackSpeed(AudioPlayer player) async {
    try {
      if (player.speed != 1.0) {
        await player.setSpeed(1.0);
      }
    } catch (_) {}
  }

  void _invokeSafely(VoidCallback? callback) {
    if (callback == null) return;
    try {
      callback();
    } catch (error) {
      debugPrint('[SharedAudioPlayer] onRevoked callback error: $error');
    }
  }
}
