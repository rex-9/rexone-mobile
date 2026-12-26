// lib/services/speech.service.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:just_audio/just_audio.dart';
import 'package:record/record.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/models/models.dart';
import 'package:rexone_mobile/routes/routes.dart';
import 'package:rexone_mobile/services/api.service.dart';
import 'package:rexone_mobile/services/permission.service.dart';
import 'package:rexone_mobile/services/shared_audio_player.service.dart';
import 'package:rexone_mobile/services/socket.service.dart';

/// Shared live STT + TTS client. Any controller can `Get.find<SpeechService>()`.
///
/// Owns the microphone, SpeechLiveChannel PCM stream, TTS HTTP queue, and
/// URL playback. Feature controllers keep their own text fields and message UI.
class SpeechService extends GetxService with WidgetsBindingObserver {
  static const String _sharedOwnerId = 'speech_tts';
  static const Duration _finalPhraseGrace = Duration(milliseconds: 500);
  static const double _speechGateMinRms = 180.0;
  static const double _speechGateFloorMultiplier = 2.2;
  static const double _speechGateMaxFloorRms = 350.0;
  static const int _speechGatePreRollChunks = 3;
  static const int _speechGateHangoverChunks = 10;

  late final ApiService _api;
  late final SocketService _socket;
  late final PermissionService _permissions;
  final AudioRecorder _recorder = AudioRecorder();
  AudioPlayer? _player;

  final RxBool isListening = false.obs;
  final RxDouble voiceLevel = 0.0.obs;
  final RxBool isPlaying = false.obs;
  final RxString liveText = ''.obs;

  bool _isStartingListen = false;
  bool _isTearingDown = false;
  Future<void>? _teardownFuture;
  bool _speechSubscribed = false;
  int _listenEpoch = 0;
  String? _activeSessionId;
  String _committedText = '';
  String _partialText = '';
  double _ambientNoiseFloorRms = 0.0;
  bool _speechGateOpen = false;
  int _silentChunksSinceSpeech = 0;
  final List<Uint8List> _preRollChunks = <Uint8List>[];
  StreamSubscription<Amplitude>? _amplitudeSub;
  StreamSubscription<Uint8List>? _pcmSub;
  StreamSubscription<bool>? _connSub;
  StreamSubscription<PlayerState>? _playerStateSub;
  final BytesBuilder _pcmBuffer = BytesBuilder(copy: false);

  bool get isListenSessionActive =>
      isListening.value || _speechSubscribed || _isStartingListen;

  bool get isBusy => isListenSessionActive || isPlaying.value;

  String get sttLanguage {
    final code = (Get.locale?.languageCode ?? AppConstants.localeEn)
        .toLowerCase();
    return code == AppConstants.localeMy
        ? AppConstants.speechLocaleMy
        : AppConstants.speechLocaleEn;
  }

  @override
  void onInit() {
    super.onInit();
    _api = Get.find<ApiService>();
    _socket = Get.find<SocketService>();
    _permissions = Get.find<PermissionService>();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      if (isListening.value || _speechSubscribed) {
        unawaited(stopListening());
      }
      if (isPlaying.value) {
        unawaited(stopPlayback());
      }
    }
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(stopListening());
    unawaited(stopPlayback());
    unawaited(_recorder.dispose());
    super.onClose();
  }

  // ============================================================
  // TTS (TEXT-TO-SPEECH) HTTP
  // ============================================================

  /// Queues background TTS synthesis for an existing chat message.
  Future<ApiResponse<Map<String, dynamic>>> textToSpeech(
    String messageId, {
    bool showLoading = false,
  }) async {
    final response = await _api.post(ServerRoutes.textToSpeech, {
      SpeechKeys.messageId: messageId,
    }, showLoading: showLoading);
    return _api.parseRecord<Map<String, dynamic>>(response);
  }

  // ============================================================
  // STT (SPEECH-TO-TEXT) HTTP
  // ============================================================

  /// Transcribes recorded audio bytes synchronously using `/v1/speech/stt`.
  Future<ApiResponse<String>> speechToTextFromFile(
    Uint8List audioBytes, {
    String filename = 'audio.wav',
    bool showLoading = true,
  }) async {
    final form = FormData({
      SpeechKeys.audio: MultipartFile(
        audioBytes,
        filename: filename,
        contentType: 'audio/wav',
      ),
    });
    final response = await _api.postMultipart(
      ServerRoutes.speechToText,
      form,
      showLoading: showLoading,
    );
    return _api.parseRecord<String>(
      response,
      (json) => json[SpeechKeys.text]?.toString() ?? '',
    );
  }

  /// Transcribes remote audio from a URL synchronously using `/v1/speech/stt`.
  Future<ApiResponse<String>> speechToTextFromUrl(
    String audioUrl, {
    bool showLoading = true,
  }) async {
    final response = await _api.post(ServerRoutes.speechToText, {
      SpeechKeys.audioUrl: audioUrl,
    }, showLoading: showLoading);
    return _api.parseRecord<String>(
      response,
      (json) => json[SpeechKeys.text]?.toString() ?? '',
    );
  }

  // ============================================================
  // TTS PLAYBACK
  // ============================================================
  Future<void> playUrl(String url) async {
    await stopPlayback();
    isPlaying.value = true;
    try {
      final player = await SharedAudioPlayer.instance.acquire(
        ownerId: _sharedOwnerId,
        onRevoked: _onPlaybackRevoked,
      );
      _player = player;
      await player.setAudioSource(
        SharedAudioPlayer.taggedUriSource(
          Uri.parse(url),
          id: SpeechKeys.ttsMediaId,
          title: AppLocales.ai.title.tr,
        ),
      );
      if (!identical(_player, player)) return;
      await _playerStateSub?.cancel();
      _playerStateSub = player.playerStateStream.listen((state) {
        if (!identical(_player, player)) return;
        if (state.processingState == ProcessingState.completed) {
          unawaited(stopPlayback());
        }
      });
      await player.play();
    } catch (_) {
      await stopPlayback();
      rethrow;
    }
  }

  void _onPlaybackRevoked() {
    final sub = _playerStateSub;
    _playerStateSub = null;
    if (sub != null) unawaited(sub.cancel());
    _player = null;
    isPlaying.value = false;
  }

  Future<void> stopPlayback() async {
    final sub = _playerStateSub;
    _playerStateSub = null;
    if (sub != null) await sub.cancel();
    _player = null;
    isPlaying.value = false;
    await SharedAudioPlayer.instance.release(_sharedOwnerId);
  }

  // ============================================================
  // LIVE STT
  // ============================================================
  Future<ESpeechListenResult> startListening({
    String seed = '',
    String? language,
    String? sessionId,
  }) async {
    if (_teardownFuture != null) {
      await _teardownFuture;
    }
    if (isListening.value || _isStartingListen) {
      return ESpeechListenResult.alreadyListening;
    }

    if (!_socket.isConnected.value) {
      return ESpeechListenResult.disconnected;
    }

    if (!await _permissions.requestMicrophone() ||
        !await _recorder.hasPermission()) {
      return ESpeechListenResult.permissionDenied;
    }

    await stopPlayback();

    _isStartingListen = true;
    final epoch = ++_listenEpoch;
    try {
      _committedText = seed;
      _partialText = '';
      liveText.value = seed;
      _activeSessionId = sessionId;
      _resetSpeechGate();

      final subParams = <String, dynamic>{
        if (language != null && language.isNotEmpty)
          SpeechKeys.language: language,
        if (sessionId != null && sessionId.isNotEmpty)
          SpeechKeys.sessionId: sessionId,
      };
      final subscribed = await _socket.subscribe(
        SpeechKeys.channel,
        params: subParams.isEmpty ? null : subParams,
      );
      if (epoch != _listenEpoch) {
        if (subscribed) {
          _socket.perform(SpeechKeys.channel, SpeechKeys.stop);
          _socket.unsubscribe(SpeechKeys.channel);
        }
        return ESpeechListenResult.failed;
      }
      if (!subscribed) {
        return ESpeechListenResult.disconnected;
      }
      _speechSubscribed = true;

      final stream = await _recorder.startStream(_buildRecordConfig());
      if (epoch != _listenEpoch) {
        try {
          if (await _recorder.isRecording()) {
            await _recorder.stop();
          }
        } catch (e) {
          debugPrint('🎤 [SpeechService] Recorder stop error: $e');
        }
        return ESpeechListenResult.failed;
      }

      isListening.value = true;
      voiceLevel.value = 0;

      _pcmSub = stream.listen(
        _onPcmChunk,
        onError: (Object e) {
          debugPrint('🎤 [SpeechService] PCM stream error: $e');
          unawaited(stopListening());
        },
      );

      await _amplitudeSub?.cancel();
      _amplitudeSub = _recorder
          .onAmplitudeChanged(const Duration(milliseconds: 100))
          .listen((amplitude) {
            voiceLevel.value = _normalizeAmplitude(amplitude.current);
          });

      await _connSub?.cancel();
      _connSub = _socket.isConnected.listen((connected) {
        if (!connected && (isListening.value || _speechSubscribed)) {
          unawaited(stopListening());
        }
      });

      return ESpeechListenResult.started;
    } catch (e) {
      debugPrint('🎤 [SpeechService] Error starting live listen: $e');
      await stopListening();
      return ESpeechListenResult.failed;
    } finally {
      _isStartingListen = false;
    }
  }

  Future<void> stopListening({Duration? finalPhraseGrace}) {
    if (_isTearingDown && _teardownFuture != null) {
      return _teardownFuture!;
    }
    if (!isListening.value && !_speechSubscribed && !_isStartingListen) {
      return Future.value();
    }
    _promotePendingPartialToLiveText();
    isListening.value = false;
    voiceLevel.value = 0;

    final grace = finalPhraseGrace ?? _finalPhraseGrace;
    if (grace <= Duration.zero && _speechSubscribed) {
      _pcmBuffer.clear();
      _speechSubscribed = false;
      _socket.perform(SpeechKeys.channel, SpeechKeys.cancel);
      _socket.unsubscribe(SpeechKeys.channel);
    }

    _isTearingDown = true;
    _listenEpoch++;
    final future = _performTeardown(
      immediate: false,
      finalPhraseGrace: grace,
    ).whenComplete(() {
      _isTearingDown = false;
      _teardownFuture = null;
    });
    _teardownFuture = future;
    return future;
  }

  Future<void> cancelListening() {
    _partialText = '';
    final wasListening = isListening.value;
    final wasSubscribed = _speechSubscribed;
    _speechSubscribed = false;
    isListening.value = false;
    voiceLevel.value = 0;
    _pcmBuffer.clear();
    _resetSpeechGate();

    if (wasSubscribed) {
      _socket.perform(SpeechKeys.channel, SpeechKeys.cancel);
      _socket.unsubscribe(SpeechKeys.channel);
    }
    _activeSessionId = null;

    if (_isTearingDown && _teardownFuture != null) {
      _listenEpoch++;
      return _teardownFuture!;
    }
    if (!wasListening &&
        !wasSubscribed &&
        !_isStartingListen &&
        _pcmSub == null) {
      return Future.value();
    }

    _isTearingDown = true;
    _listenEpoch++;
    final future = _performTeardown(
      immediate: true,
      finalPhraseGrace: Duration.zero,
    ).whenComplete(() {
      _isTearingDown = false;
      _teardownFuture = null;
    });
    _teardownFuture = future;
    return future;
  }

  Future<void> _performTeardown({
    required bool immediate,
    required Duration finalPhraseGrace,
  }) async {
    await _pcmSub?.cancel();
    _pcmSub = null;
    await _amplitudeSub?.cancel();
    _amplitudeSub = null;
    await _connSub?.cancel();
    _connSub = null;

    if (!immediate && _speechSubscribed && _pcmBuffer.isNotEmpty) {
      _flushPcm();
    }
    _pcmBuffer.clear();
    _resetSpeechGate();

    try {
      if (await _recorder.isRecording()) {
        await _recorder.stop();
      }
    } catch (e) {
      debugPrint('🎤 [SpeechService] Teardown recorder stop error: $e');
    }

    if (!immediate && _speechSubscribed) {
      _socket.perform(SpeechKeys.channel, SpeechKeys.audioEnd);
      if (finalPhraseGrace > Duration.zero) {
        await Future<void>.delayed(finalPhraseGrace);
      }
      _socket.perform(SpeechKeys.channel, SpeechKeys.stop);
      _socket.unsubscribe(SpeechKeys.channel);
      _speechSubscribed = false;
      _activeSessionId = null;
    }
  }

  void _promotePendingPartialToLiveText() {
    final partial = _partialText.trim();
    if (partial.isNotEmpty) {
      _committedText = _joinSpeech(_committedText, partial);
      liveText.value = _committedText;
    } else {
      _committedText = liveText.value;
    }
    _partialText = '';
  }

  void _resetSpeechGate() {
    _ambientNoiseFloorRms = 0.0;
    _speechGateOpen = false;
    _silentChunksSinceSpeech = 0;
    _preRollChunks.clear();
  }

  RecordConfig _buildRecordConfig() {
    final isIos = Platform.isIOS;
    return RecordConfig(
      encoder: AudioEncoder.pcm16bits,
      sampleRate: AppConstants.speechSampleRate,
      numChannels: AppConstants.speechNumChannels,
      streamBufferSize: AppConstants.speechChunkBytes,
      autoGain: !isIos,
      noiseSuppress: !isIos,
      echoCancel: false,
      androidConfig: const AndroidRecordConfig(
        audioSource: AndroidAudioSource.voiceRecognition,
      ),
      iosConfig: const IosRecordConfig(
        categoryOptions: [
          IosAudioCategoryOption.defaultToSpeaker,
          IosAudioCategoryOption.allowBluetooth,
          IosAudioCategoryOption.allowBluetoothA2DP,
        ],
      ),
    );
  }

  /// Called by [SocketController] for SpeechLiveChannel partial/final/error.
  void onSpeechEvent(SocketMessage event, ESpeechEventType eventType) {
    if (!_speechSubscribed && !isListening.value) return;
    final incomingSessionId = event.data?[SpeechKeys.sessionId]?.toString();
    if (_activeSessionId != null &&
        incomingSessionId != null &&
        incomingSessionId.isNotEmpty &&
        incomingSessionId != _activeSessionId) {
      return;
    }

    switch (eventType) {
      case ESpeechEventType.partial:
        _partialText = _mergePartial(_partialText, event.message ?? '');
        liveText.value = _joinSpeech(_committedText, _partialText);
      case ESpeechEventType.finalPhrase:
        _committedText = _joinSpeech(_committedText, event.message ?? '');
        _partialText = '';
        liveText.value = _committedText;
      case ESpeechEventType.error:
        unawaited(stopListening());
      case ESpeechEventType.unknown:
        break;
    }
  }

  void _onPcmChunk(Uint8List chunk) {
    if (!_speechSubscribed) return;

    final rms = _computePcm16Rms(chunk);
    final gateThreshold = math.max(
      _speechGateMinRms,
      _ambientNoiseFloorRms * _speechGateFloorMultiplier,
    );

    if (rms >= gateThreshold) {
      if (!_speechGateOpen) {
        _speechGateOpen = true;
        for (final pre in _preRollChunks) {
          _pcmBuffer.add(pre);
        }
        _preRollChunks.clear();
      }
      _silentChunksSinceSpeech = 0;
      _pcmBuffer.add(chunk);
      if (_pcmBuffer.length >= AppConstants.speechChunkBytes) {
        _flushPcm();
      }
      return;
    }

    if (!_speechGateOpen && rms < 450.0) {
      final adapted = _ambientNoiseFloorRms == 0.0
          ? rms
          : (_ambientNoiseFloorRms * 0.94) + (rms * 0.06);
      _ambientNoiseFloorRms = adapted.clamp(0.0, _speechGateMaxFloorRms);
    }

    if (_speechGateOpen) {
      _pcmBuffer.add(chunk);
      if (_pcmBuffer.length >= AppConstants.speechChunkBytes) {
        _flushPcm();
      }
      _silentChunksSinceSpeech++;
      if (_silentChunksSinceSpeech >= _speechGateHangoverChunks) {
        _flushPcm();
        _socket.perform(SpeechKeys.channel, SpeechKeys.audioEnd);
        _speechGateOpen = false;
        _silentChunksSinceSpeech = 0;
      }
      return;
    }

    _preRollChunks.add(chunk);
    if (_preRollChunks.length > _speechGatePreRollChunks) {
      _preRollChunks.removeAt(0);
    }
  }

  double _computePcm16Rms(Uint8List bytes) {
    final sampleCount = bytes.length ~/ 2;
    if (sampleCount == 0) return 0.0;
    final view = ByteData.sublistView(bytes);
    double sumSquares = 0.0;
    for (var i = 0; i < sampleCount; i++) {
      final sample = view.getInt16(i * 2, Endian.little).toDouble();
      sumSquares += sample * sample;
    }
    return math.sqrt(sumSquares / sampleCount);
  }

  void _flushPcm() {
    if (_pcmBuffer.isEmpty || !_speechSubscribed) return;
    final bytes = _pcmBuffer.takeBytes();
    if (bytes.isEmpty) return;
    _socket.perform(SpeechKeys.channel, SpeechKeys.audio, {
      SpeechKeys.chunk: base64Encode(bytes),
    });
  }

  String _joinSpeech(String committed, String incoming) {
    final next = incoming.trim();
    if (next.isEmpty) return committed;
    if (committed.isEmpty) return next;
    if (committed.endsWith(' ') || committed.endsWith('\n')) {
      return '$committed$next';
    }
    return '$committed $next';
  }

  String _mergePartial(String current, String incoming) {
    final next = incoming.trim();
    if (next.isEmpty) return current;
    if (current.isEmpty) return next;
    final currentLower = current.toLowerCase();
    final nextLower = next.toLowerCase();
    if (nextLower.startsWith(currentLower) ||
        currentLower.startsWith(nextLower)) {
      return next;
    }
    return _joinSpeech(current, next);
  }

  double _normalizeAmplitude(double db) {
    return ((db + 50) / 50).clamp(0.0, 1.0);
  }
}
