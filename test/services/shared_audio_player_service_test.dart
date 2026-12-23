// test/services/shared_audio_player_service_test.dart
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:rexone_mobile/locales/locales.dart';
import 'package:rexone_mobile/models/models.dart';
import 'package:rexone_mobile/modules/media/audio/services/audio_player.service.dart';
import 'package:rexone_mobile/services/api.service.dart';
import 'package:rexone_mobile/services/media.service.dart';
import 'package:rexone_mobile/services/permission.service.dart';
import 'package:rexone_mobile/services/shared_audio_player.service.dart';
import 'package:rexone_mobile/services/socket.service.dart';
import 'package:rexone_mobile/services/speech.service.dart';
import 'package:rexone_mobile/services/storage.service.dart';

import '../mocks/test_services.dart';

class _NoopApiService extends ApiService {
  @override
  void onInit() {}
}

class _FakeSharedAudioPlayer implements AudioPlayer {
  final StreamController<PlayerState> _stateController =
      StreamController<PlayerState>.broadcast();
  final StreamController<bool> _playingController =
      StreamController<bool>.broadcast();
  final StreamController<Duration> _positionController =
      StreamController<Duration>.broadcast();
  final StreamController<Duration> _bufferedController =
      StreamController<Duration>.broadcast();
  final StreamController<ProcessingState> _processingController =
      StreamController<ProcessingState>.broadcast();
  final StreamController<Duration?> _durationController =
      StreamController<Duration?>.broadcast();

  AudioSource? _source;
  ProcessingState _processingState = ProcessingState.idle;
  bool _playing = false;
  Duration _position = Duration.zero;
  double _speed = 1.0;

  int setAudioSourceCalls = 0;
  int playCalls = 0;
  int pauseCalls = 0;
  int stopCalls = 0;
  int seekCalls = 0;
  int disposeCalls = 0;
  Duration? lastSeekPosition;
  final List<double> speedHistory = [];
  final List<AudioSource> loadedSources = [];
  Future<void> Function()? onStopOverride;

  @override
  AudioSource? get audioSource => _source;

  @override
  ProcessingState get processingState => _processingState;

  @override
  bool get playing => _playing;

  @override
  Duration get position => _position;

  @override
  double get speed => _speed;

  @override
  Stream<PlayerState> get playerStateStream => _stateController.stream;

  @override
  Stream<bool> get playingStream => _playingController.stream;

  @override
  Stream<Duration> get positionStream => _positionController.stream;

  @override
  Stream<Duration> get bufferedPositionStream => _bufferedController.stream;

  @override
  Stream<ProcessingState> get processingStateStream =>
      _processingController.stream;

  @override
  Stream<Duration?> get durationStream => _durationController.stream;

  void emitPosition(Duration value) {
    _position = value;
    _positionController.add(value);
  }

  void emitDuration(Duration? value) {
    _durationController.add(value);
  }

  void emitState(bool playing, ProcessingState processingState) {
    _playing = playing;
    _processingState = processingState;
    _playingController.add(playing);
    _processingController.add(processingState);
    _stateController.add(PlayerState(playing, processingState));
  }

  @override
  Future<Duration?> setAudioSource(
    AudioSource source, {
    bool preload = true,
    int? initialIndex,
    Duration? initialPosition,
  }) async {
    setAudioSourceCalls++;
    loadedSources.add(source);
    _source = source;
    _processingState = ProcessingState.ready;
    _processingController.add(_processingState);
    if (initialPosition != null) {
      _position = initialPosition;
    }
    return const Duration(minutes: 3);
  }

  @override
  Future<void> play() async {
    playCalls++;
    emitState(true, ProcessingState.ready);
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
    emitState(false, ProcessingState.ready);
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    if (onStopOverride != null) {
      await onStopOverride!();
    }
    _playing = false;
    _processingState = ProcessingState.idle;
    _playingController.add(false);
    _processingController.add(ProcessingState.idle);
    _stateController.add(PlayerState(false, ProcessingState.idle));
  }

  @override
  Future<void> seek(Duration? position, {int? index}) async {
    seekCalls++;
    lastSeekPosition = position;
    if (position != null) {
      _position = position;
      _positionController.add(position);
    }
  }

  @override
  Future<void> setSpeed(double speed) async {
    _speed = speed;
    speedHistory.add(speed);
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
    await _stateController.close();
    await _playingController.close();
    await _positionController.close();
    await _bufferedController.close();
    await _processingController.close();
    await _durationController.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeSharedAudioPlayer fakePlayer;
  late int factoryCallCount;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.llfbandit.record/messages'),
          (call) async => null,
        );
    Get.testMode = true;
    Get.clearTranslations();
    Get.addTranslations(AppTranslations().keys);
    Get.locale = const Locale('en', 'US');

    factoryCallCount = 0;
    fakePlayer = _FakeSharedAudioPlayer();
    await SharedAudioPlayer.resetForTesting(
      playerFactory: () {
        factoryCallCount++;
        return fakePlayer;
      },
    );
  });

  tearDown(() async {
    await SharedAudioPlayer.resetForTesting();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.llfbandit.record/messages'),
          null,
        );
    Get.reset();
  });

  group('SharedAudioPlayer single-instance ownership', () {
    test('constructs only one AudioPlayer across handoffs and never disposes it', () async {
      final events = <String>[];
      fakePlayer.onStopOverride = () async => events.add('player.stop');

      final p1 = await SharedAudioPlayer.instance.acquire(
        ownerId: 'owner_a',
        onRevoked: () => events.add('revoke:owner_a'),
      );
      await p1.setSpeed(1.5);
      await p1.play();

      expect(factoryCallCount, equals(1));
      expect(SharedAudioPlayer.instance.isOwner('owner_a'), isTrue);
      expect(SharedAudioPlayer.instance.playerFor('owner_a'), same(p1));
      expect(SharedAudioPlayer.instance.playerFor('owner_b'), isNull);

      final p2 = await SharedAudioPlayer.instance.acquire(
        ownerId: 'owner_b',
        onRevoked: () => events.add('revoke:owner_b'),
      );

      expect(factoryCallCount, equals(1));
      expect(p2, same(p1));
      expect(fakePlayer.disposeCalls, equals(0));
      expect(SharedAudioPlayer.instance.isOwner('owner_a'), isFalse);
      expect(SharedAudioPlayer.instance.isOwner('owner_b'), isTrue);
      expect(events, equals(['revoke:owner_a', 'player.stop']));
      expect(fakePlayer.speed, equals(1.0));
    });

    test('re-acquiring by the same owner does not revoke or stop playback', () async {
      var revokedCount = 0;
      final p1 = await SharedAudioPlayer.instance.acquire(
        ownerId: 'media_player',
        onRevoked: () => revokedCount++,
      );
      await p1.play();

      final p2 = await SharedAudioPlayer.instance.acquire(
        ownerId: 'media_player',
        onRevoked: () => revokedCount += 10,
      );

      expect(p2, same(p1));
      expect(revokedCount, equals(0));
      expect(fakePlayer.stopCalls, equals(0));
      expect(fakePlayer.playing, isTrue);

      await SharedAudioPlayer.instance.acquire(ownerId: 'speech_tts');
      expect(revokedCount, equals(10));
    });

    test('stale release from previous owner never disrupts current owner', () async {
      await SharedAudioPlayer.instance.acquire(ownerId: 'owner_a');
      final p2 = await SharedAudioPlayer.instance.acquire(ownerId: 'owner_b');
      await p2.play();

      final stopCountBefore = fakePlayer.stopCalls;
      await SharedAudioPlayer.instance.release('owner_a');

      expect(SharedAudioPlayer.instance.isOwner('owner_b'), isTrue);
      expect(fakePlayer.stopCalls, equals(stopCountBefore));
      expect(fakePlayer.playing, isTrue);

      await SharedAudioPlayer.instance.release('owner_b');
      expect(SharedAudioPlayer.instance.currentOwnerId, isNull);
      expect(fakePlayer.stopCalls, equals(stopCountBefore + 1));
      expect(fakePlayer.disposeCalls, equals(0));
    });

    test('serializes concurrent acquire calls and survives onRevoked releasing or throwing', () async {
      final stopGate = Completer<void>();
      var stopInvocations = 0;
      fakePlayer.onStopOverride = () async {
        stopInvocations++;
        if (stopInvocations == 1) {
          await stopGate.future;
        }
      };

      var ownerARevoked = false;
      await SharedAudioPlayer.instance.acquire(
        ownerId: 'owner_a',
        onRevoked: () {
          ownerARevoked = true;
          unawaited(SharedAudioPlayer.instance.release('owner_a'));
          throw StateError('Simulated listener error');
        },
      );

      final bFuture = SharedAudioPlayer.instance.acquire(ownerId: 'owner_b');
      final cFuture = SharedAudioPlayer.instance.acquire(ownerId: 'owner_c');

      stopGate.complete();
      final players = await Future.wait([bFuture, cFuture]);

      expect(ownerARevoked, isTrue);
      expect(factoryCallCount, equals(1));
      expect(players[0], same(fakePlayer));
      expect(players[1], same(fakePlayer));
      expect(SharedAudioPlayer.instance.currentOwnerId, equals('owner_c'));
    });

    test('tagged source helpers always attach valid MediaItem metadata', () {
      final fileSource = SharedAudioPlayer.taggedFileSource(
        '/tmp/sample.m4a',
        id: 'file-1',
        title: 'Local Audio',
        album: 'Library',
      );
      expect(fileSource, isA<UriAudioSource>());
      final fileTag = (fileSource as UriAudioSource).tag;
      expect(fileTag, isA<MediaItem>());
      expect((fileTag as MediaItem).id, equals('file-1'));
      expect(fileTag.title, equals('Local Audio'));
      expect(fileTag.album, equals('Library'));

      final uriWithEmptyHeaders = SharedAudioPlayer.taggedUriSource(
        Uri.parse('https://cdn.example.com/audio.mp3'),
        id: 'uri-1',
        title: 'Remote Track',
        headers: const {},
      );
      expect(uriWithEmptyHeaders, isA<UriAudioSource>());
      final uriSource = uriWithEmptyHeaders as UriAudioSource;
      expect(uriSource.headers, isNull);
      expect(uriSource.tag, isA<MediaItem>());
      expect((uriSource.tag as MediaItem).id, equals('uri-1'));

      final uriWithAuth = SharedAudioPlayer.taggedUriSource(
        Uri.parse('https://cdn.example.com/private.mp3'),
        id: 'uri-2',
        title: 'Private Track',
        headers: const {'Authorization': 'Bearer token'},
      );
      expect(
        (uriWithAuth as UriAudioSource).headers?['Authorization'],
        equals('Bearer token'),
      );
    });
  });

  group('AudioPlayerService <-> SpeechService shared handoff', () {
    test('hands off single AudioPlayer cleanly and preserves AudioPlayerService resume position', () async {
      final fakeMedia = FakeMediaService();
      final fakeStorage = FakeStorageService();
      final asset = AssetModel.fromJson({
        'id': 'asset-audio-1',
        'name': 'lesson.m4a',
        'title': 'Lesson 1',
        'format': 'audio',
        'type': 'audio',
        'url': 'https://cdn.example.com/lesson.m4a',
        'metadata': {'duration_secs': 180},
      });
      fakeMedia.playbackByAssetId[asset.id] = ApiResponse.success(
        message: 'OK',
        statusCode: 200,
        data: const MediaPlaybackModel(
          assetId: 'asset-audio-1',
          delivery: MediaDelivery(
            type: 'presigned_url',
            url: 'https://cdn.example.com/lesson.m4a',
          ),
          media: MediaDetails(
            contentType: 'audio/mp4',
            format: 'audio',
            durationSecs: 180,
          ),
        ),
      );

      Get.put<ApiService>(_NoopApiService());
      Get.put<SocketService>(FakeSocketService());
      Get.put<PermissionService>(FakePermissionService());
      Get.put<StorageService>(fakeStorage);
      Get.put<MediaService>(fakeMedia);

      final audioService = Get.put(AudioPlayerService());
      final speechService = Get.put(SpeechService());

      await audioService.setAssets([asset]);
      final started = await audioService.play(0);

      expect(started, isTrue);
      expect(factoryCallCount, equals(1));
      expect(audioService.isPlaying.value, isTrue);
      expect(SharedAudioPlayer.instance.currentOwnerId, equals('media_player'));
      expect((fakePlayer.audioSource as UriAudioSource).tag, isA<MediaItem>());

      // Simulate playback progress to 35 seconds.
      fakePlayer.emitDuration(const Duration(seconds: 180));
      fakePlayer.emitPosition(const Duration(seconds: 35));
      await Future<void>.delayed(Duration.zero);
      expect(audioService.position.value, equals(const Duration(seconds: 35)));

      // SpeechService TTS acquires the single shared player -> revokes AudioPlayerService.
      await speechService.playUrl('https://cdn.example.com/tts.mp3');

      expect(factoryCallCount, equals(1));
      expect(fakePlayer.disposeCalls, equals(0));
      expect(SharedAudioPlayer.instance.currentOwnerId, equals('speech_tts'));
      expect(speechService.isPlaying.value, isTrue);
      expect(audioService.isPlaying.value, isFalse);
      expect(audioService.hasSession.value, isTrue);
      expect(audioService.position.value, equals(const Duration(seconds: 35)));
      expect((fakePlayer.audioSource as UriAudioSource).tag, isA<MediaItem>());

      // Resuming AudioPlayerService revokes SpeechService and seeks back to 35s.
      final resumed = await audioService.toggle();

      expect(resumed, isTrue);
      expect(factoryCallCount, equals(1));
      expect(fakePlayer.disposeCalls, equals(0));
      expect(SharedAudioPlayer.instance.currentOwnerId, equals('media_player'));
      expect(speechService.isPlaying.value, isFalse);
      expect(audioService.isPlaying.value, isTrue);
      expect(fakePlayer.lastSeekPosition, equals(const Duration(seconds: 35)));

      await audioService.dismiss();
      expect(SharedAudioPlayer.instance.currentOwnerId, isNull);
      expect(fakePlayer.disposeCalls, equals(0));
    });
  });
}
