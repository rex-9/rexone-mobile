// lib/helpers/voice_dictation_guard.dart
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

/// Enforces safe duration and silence boundaries on live composer dictation.
class VoiceDictationGuard {
  VoiceDictationGuard({
    required this.elapsedSeconds,
    required this.onAutoStop,
    this.maxDurationSeconds = defaultMaxDurationSeconds,
    this.silenceTimeout = defaultSilenceTimeout,
  });

  static const int defaultMaxDurationSeconds = 120;
  static const Duration defaultSilenceTimeout = Duration(seconds: 12);
  static const String stopReasonMaxDuration = 'max_duration';
  static const String stopReasonSilence = 'silence';

  final RxInt elapsedSeconds;
  final ValueChanged<String> onAutoStop;
  final int maxDurationSeconds;
  final Duration silenceTimeout;

  Timer? _tickTimer;
  Timer? _silenceTimer;
  bool _active = false;

  void start() {
    stop();
    _active = true;
    elapsedSeconds.value = 0;

    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_active) return;
      final next = elapsedSeconds.value + 1;
      elapsedSeconds.value = next;
      if (next >= maxDurationSeconds) {
        stop();
        onAutoStop(stopReasonMaxDuration);
      }
    });

    _resetSilenceTimer();
  }

  void noteSpeechActivity() {
    if (!_active) return;
    _resetSilenceTimer();
  }

  void _resetSilenceTimer() {
    _silenceTimer?.cancel();
    _silenceTimer = Timer(silenceTimeout, () {
      if (!_active) return;
      stop();
      onAutoStop(stopReasonSilence);
    });
  }

  void stop() {
    _active = false;
    _tickTimer?.cancel();
    _tickTimer = null;
    _silenceTimer?.cancel();
    _silenceTimer = null;
  }

  void dispose() {
    stop();
  }
}
