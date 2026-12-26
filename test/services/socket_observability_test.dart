import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/models/models.dart';
import 'package:rexone_mobile/services/log.service.dart';
import 'package:rexone_mobile/services/socket.service.dart';

class _FakeWebSocket extends Fake implements WebSocket {
  final List<String> sent = [];
  int? _closeCode;

  @override
  int? get closeCode => _closeCode;

  @override
  String? get closeReason => null;

  @override
  void add(dynamic data) => sent.add(data.toString());

  @override
  Future close([int? code, String? reason]) async {
    _closeCode = code;
  }
}

class _FakeLogService extends GetxService implements LogService {
  final List<Map<String, dynamic>> logged = [];

  @override
  Future<void> logError(
    String message, {
    Object? error,
    StackTrace? stackTrace,
    LogMetadata? metadata,
    String severity = LogConstants.severityError,
    List<String>? stackTraceLines,
  }) async {
    logged.add({
      'message': message,
      'severity': severity,
      'metadata': metadata?.toJson(),
    });
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SocketService socketService;
  late _FakeLogService fakeLog;
  late _FakeWebSocket fakeWs;

  setUp(() {
    Get.reset();
    Get.testMode = true;
    fakeLog = Get.put<LogService>(_FakeLogService()) as _FakeLogService;
    socketService = Get.put<SocketService>(SocketService());
    fakeWs = _FakeWebSocket();
    socketService.debugAttachSocketForTest(fakeWs, token: 'test-token');
  });

  tearDown(() {
    socketService.disconnect();
    Get.reset();
  });

  test('subscribes to NotificationChannel only after ActionCable welcome', () {
    expect(fakeWs.sent, isEmpty);
    socketService.debugInjectRawFrame(fakeWs, jsonEncode({'type': 'welcome'}));
    expect(fakeWs.sent.length, 1);
    final frame = jsonDecode(fakeWs.sent.first) as Map<String, dynamic>;
    expect(frame['command'], SocketKeys.subscribe);
    expect(frame['identifier'], contains(SocketKeys.notificationChannel));
  });

  test('logs parse error with allowed Client::Log metadata keys only', () {
    socketService.debugInjectRawFrame(fakeWs, '{not valid json');
    expect(fakeLog.logged.length, 1);
    expect(fakeLog.logged.first['metadata']['component'], LogConstants.socketService);
    expect(fakeLog.logged.first['metadata']['error_type'], LogConstants.wsParseError);
  });

  test('invokes onUnauthorizedDisconnect on server disconnect frame', () {
    String? reason;
    socketService.onUnauthorizedDisconnect = (r) => reason = r;
    socketService.debugInjectRawFrame(
      fakeWs,
      jsonEncode({'type': 'disconnect', 'reason': 'unauthorized', 'reconnect': false}),
    );
    expect(reason, 'unauthorized');
    expect(socketService.isConnected.value, isFalse);
  });

  test('does not mark iOS inactive as background', () {
    socketService.didChangeAppLifecycleState(AppLifecycleState.inactive);
    socketService.debugInjectRawFrame(fakeWs, '{broken');
    expect(fakeLog.logged.length, 1);
  });
}
