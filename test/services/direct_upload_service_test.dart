import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/routes/routes.dart';
import 'package:rexone_mobile/services/api.service.dart';
import 'package:rexone_mobile/services/direct_upload.service.dart';

class _FakeDirectUploadApi extends ApiService {
  final List<({String url, dynamic body})> postCalls = [];
  final List<String> deleteCalls = [];
  final Map<String, Response<dynamic> Function(dynamic body)> postHandlers = {};
  Response<dynamic>? deleteResponse;

  @override
  void onInit() {}

  @override
  Future<Response<T>> post<T>(
    String? url,
    dynamic body, {
    String? contentType,
    Decoder<T>? decoder,
    Map<String, String>? headers,
    Map<String, dynamic>? query,
    Progress? uploadProgress,
    bool showLoading = true,
  }) async {
    postCalls.add((url: url ?? '', body: body));
    final handler = postHandlers[url];
    if (handler != null) {
      return handler(body) as Response<T>;
    }
    return const Response<dynamic>(statusCode: 404, body: {}) as Response<T>;
  }

  @override
  Future<Response<T>> delete<T>(
    String url, {
    String? contentType,
    Decoder<T>? decoder,
    Map<String, String>? headers,
    Map<String, dynamic>? query,
    bool showLoading = true,
  }) async {
    deleteCalls.add(url);
    return (deleteResponse ??
            const Response<dynamic>(
              statusCode: 200,
              body: {
                'status': {'code': 200, 'success': true, 'message': 'Canceled'},
              },
            ))
        as Response<T>;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeDirectUploadApi fakeApi;
  late Directory tempDir;
  late File sampleFile;

  setUp(() {
    Get.testMode = true;
    fakeApi = _FakeDirectUploadApi();
    tempDir = Directory.systemTemp.createTempSync('direct_upload_test_');
    sampleFile = File('${tempDir.path}/sample.m4a')
      ..writeAsBytesSync(List<int>.generate(25, (i) => i));
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
    Get.reset();
  });

  test('uploads single PUT direct upload and completes with AssetModel', () async {
    final putCalls = <({String url, int length, String? contentType})>[];
    fakeApi.postHandlers[ServerRoutes.assetUploadsInit] = (_) => const Response(
      statusCode: 201,
      body: {
        'status': {'code': 201, 'success': true, 'message': 'Initialized'},
        'data': {
          'asset': {'id': 'asset-1'},
          'upload': {
            'strategy': DirectUploadStrategy.single,
            'upload_id': null,
            'content_type': 'audio/mp4',
            'part_size': 25,
            'total_parts': 1,
            'parts': [
              {'part_number': 1, 'url': 'https://s3.example.com/single-put'},
            ],
          },
        },
      },
    );
    fakeApi.postHandlers[ServerRoutes.assetUploadComplete('asset-1')] =
        (_) => const Response(
          statusCode: 200,
          body: {
            'status': {'code': 200, 'success': true, 'message': 'Completed'},
            'data': {
              'id': 'asset-1',
              'name': 'user/1/sample.m4a',
              'url': 'https://s3.example.com/user/1/sample.m4a',
              'type': 'general',
              'source': 'upload',
              'status': 'ready',
              'size_bytes': 25,
            },
          },
        );

    final service = DirectUploadService(
      api: fakeApi,
      putPart: ({
        required String url,
        required File file,
        required int start,
        required int end,
        String? contentType,
        void Function(int sentBytes)? onBytes,
      }) async {
        putCalls.add((url: url, length: end - start, contentType: contentType));
        onBytes?.call(end - start);
        return '"etag-single"';
      },
    );

    final progressValues = <double>[];
    final res = await service.uploadFile(
      filePath: sampleFile.path,
      onProgress: progressValues.add,
    );

    expect(res.success, isTrue);
    expect(res.asset?.id, equals('asset-1'));
    expect(putCalls.single.length, equals(25));
    expect(putCalls.single.contentType, equals('audio/mp4'));
    expect(progressValues.last, equals(1.0));
  });

  test('fetches additional presigned part URLs for multipart batching', () async {
    final uploadedParts = <int, int>{};
    fakeApi.postHandlers[ServerRoutes.assetUploadsInit] = (_) => const Response(
      statusCode: 201,
      body: {
        'status': {'code': 201, 'success': true, 'message': 'Initialized'},
        'data': {
          'asset': {'id': 'asset-mp'},
          'upload': {
            'strategy': DirectUploadStrategy.multipart,
            'upload_id': 'mpu-1',
            'part_size': 10,
            'total_parts': 3,
            'parts': [
              {'part_number': 1, 'url': 'https://s3.example.com/p1'},
            ],
          },
        },
      },
    );
    fakeApi.postHandlers[ServerRoutes.assetUploadParts('asset-mp')] =
        (_) => const Response(
          statusCode: 200,
          body: {
            'status': {'code': 200, 'success': true, 'message': 'Signed'},
            'data': {
              'asset_id': 'asset-mp',
              'parts': [
                {'part_number': 2, 'url': 'https://s3.example.com/p2'},
                {'part_number': 3, 'url': 'https://s3.example.com/p3'},
              ],
            },
          },
        );
    fakeApi.postHandlers[ServerRoutes.assetUploadComplete('asset-mp')] =
        (body) {
          final parts = (body as Map)[AssetKeys.parts] as List;
          expect(parts.length, equals(3));
          return const Response(
            statusCode: 200,
            body: {
              'status': {'code': 200, 'success': true, 'message': 'Completed'},
              'data': {
                'id': 'asset-mp',
                'name': 'user/1/sample.m4a',
                'url': 'https://s3.example.com/sample.m4a',
                'type': 'general',
                'source': 'upload',
                'status': 'ready',
                'size_bytes': 25,
              },
            },
          );
        };

    final service = DirectUploadService(
      api: fakeApi,
      putPart: ({
        required String url,
        required File file,
        required int start,
        required int end,
        String? contentType,
        void Function(int sentBytes)? onBytes,
      }) async {
        final partNo = int.parse(url.split('/p').last);
        uploadedParts[partNo] = end - start;
        return '"etag-$partNo"';
      },
    );

    final res = await service.uploadFile(filePath: sampleFile.path);
    expect(res.success, isTrue);
    expect(uploadedParts, equals({1: 10, 2: 10, 3: 5}));
  });

  test('returns unsupported on HTTP 501 and supports cancellation abort', () async {
    fakeApi.postHandlers[ServerRoutes.assetUploadsInit] = (_) => const Response(
      statusCode: 501,
      body: {
        'status': {'code': 501, 'success': false, 'message': 'Unsupported'},
      },
    );

    final service = DirectUploadService(api: fakeApi);
    final unsupported = await service.uploadFile(filePath: sampleFile.path);
    expect(unsupported.unsupported, isTrue);

    fakeApi.postHandlers[ServerRoutes.assetUploadsInit] = (_) => const Response(
      statusCode: 201,
      body: {
        'status': {'code': 201, 'success': true, 'message': 'Initialized'},
        'data': {
          'asset': {'id': 'asset-cancel'},
          'upload': {
            'strategy': DirectUploadStrategy.single,
            'upload_id': null,
            'part_size': 25,
            'total_parts': 1,
            'parts': [
              {'part_number': 1, 'url': 'https://s3.example.com/p1'},
            ],
          },
        },
      },
    );

    final canceled = await service.uploadFile(
      filePath: sampleFile.path,
      isCanceled: () => true,
    );
    expect(canceled.canceled, isTrue);
    expect(fakeApi.deleteCalls, contains(ServerRoutes.assetUploadAbort('asset-cancel')));
  });

  group('real HttpClient slice PUT', () {
    late HttpOverrides? previousOverrides;
    late HttpServer server;

    setUp(() async {
      previousOverrides = HttpOverrides.current;
      HttpOverrides.global = null;
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    });

    tearDown(() async {
      await server.close(force: true);
      HttpOverrides.global = previousOverrides;
    });

    test('completes real single PUT with 200 OK and empty response body', () async {
      final receivedBytes = <int>[];
      server.listen((request) async {
        await for (final chunk in request) {
          receivedBytes.addAll(chunk);
        }
        request.response.statusCode = HttpStatus.ok;
        request.response.headers.set(HttpHeaders.etagHeader, '"real-etag-1"');
        await request.response.close();
      });

      final uploadUrl = 'http://127.0.0.1:${server.port}/upload';
      fakeApi.postHandlers[ServerRoutes.assetUploadsInit] = (_) => Response(
        statusCode: 201,
        body: {
          'status': {'code': 201, 'success': true, 'message': 'Initialized'},
          'data': {
            'asset': {'id': 'asset-real'},
            'upload': {
              'strategy': DirectUploadStrategy.single,
              'upload_id': null,
              'content_type': 'audio/mp4',
              'part_size': 25,
              'total_parts': 1,
              'parts': [
                {'part_number': 1, 'url': uploadUrl},
              ],
            },
          },
        },
      );
      fakeApi.postHandlers[ServerRoutes.assetUploadComplete('asset-real')] =
          (_) => const Response(
            statusCode: 200,
            body: {
              'status': {'code': 200, 'success': true, 'message': 'Completed'},
              'data': {
                'id': 'asset-real',
                'name': 'user/1/sample.m4a',
                'url': 'https://s3.example.com/user/1/sample.m4a',
                'type': 'general',
                'source': 'upload',
                'status': 'ready',
                'size_bytes': 25,
              },
            },
          );

      final service = DirectUploadService(api: fakeApi);
      final res = await service.uploadFile(filePath: sampleFile.path);
      expect(res.success, isTrue);
      expect(res.asset?.id, equals('asset-real'));
      expect(receivedBytes, equals(sampleFile.readAsBytesSync()));
    });

    test('includes decoded S3 XML error body and aborts on 403 PUT failure', () async {
      server.listen((request) async {
        await request.drain<void>();
        request.response.statusCode = HttpStatus.forbidden;
        request.response.write('<Error><Code>SignatureDoesNotMatch</Code></Error>');
        await request.response.close();
      });

      final uploadUrl = 'http://127.0.0.1:${server.port}/upload';
      fakeApi.postHandlers[ServerRoutes.assetUploadsInit] = (_) => Response(
        statusCode: 201,
        body: {
          'status': {'code': 201, 'success': true, 'message': 'Initialized'},
          'data': {
            'asset': {'id': 'asset-403'},
            'upload': {
              'strategy': DirectUploadStrategy.single,
              'upload_id': null,
              'part_size': 25,
              'total_parts': 1,
              'parts': [
                {'part_number': 1, 'url': uploadUrl},
              ],
            },
          },
        },
      );

      final service = DirectUploadService(api: fakeApi, maxPartAttempts: 1);
      final res = await service.uploadFile(filePath: sampleFile.path);
      expect(res.success, isFalse);
      expect(res.error, contains('S3 PUT failed (403)'));
      expect(res.error, contains('SignatureDoesNotMatch'));
      expect(fakeApi.deleteCalls, contains(ServerRoutes.assetUploadAbort('asset-403')));
    });
  });
}
