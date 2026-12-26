// lib/services/direct_upload.service.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/models/models.dart';
import 'package:rexone_mobile/routes/routes.dart';
import 'package:rexone_mobile/services/api.service.dart';

/// Result of uploading a local file via `POST /v1/assets/uploads/*`.
class DirectUploadResult {
  const DirectUploadResult({
    this.asset,
    this.response,
    this.unsupported = false,
    this.canceled = false,
    this.error,
    this.statusCode,
    this.stackTrace,
  });

  final AssetModel? asset;
  final ApiResponse<AssetModel>? response;
  final bool unsupported;
  final bool canceled;
  final String? error;
  final int? statusCode;
  final StackTrace? stackTrace;

  bool get success => asset != null && !canceled && (response?.success ?? true);
}

typedef DirectPutPartCallback = Future<String?> Function({
  required String url,
  required File file,
  required int start,
  required int end,
  String? contentType,
  void Function(int sentBytes)? onBytes,
});

/// Direct-to-Garage S3 presigned single/multipart uploader.
///
/// Streams 8 MB chunks straight from disk (`File.openRead`) to presigned S3
/// URLs, bypassing Cloudflare's 100 MB request cap and Puma worker threads.
/// Returns `unsupported: true` when the server returns HTTP 501 (e.g. local or
/// Cloudinary adapter) so callers can fall back cleanly to `/v1/assets/uploads`.
class DirectUploadService {
  DirectUploadService({
    required ApiService api,
    DirectPutPartCallback? putPart,
    HttpClient? httpClient,
    this.maxPartAttempts = 3,
  }) : _api = api,
       _putPartOverride = putPart,
       _httpClient = httpClient;

  final ApiService _api;
  final DirectPutPartCallback? _putPartOverride;
  final HttpClient? _httpClient;
  final int maxPartAttempts;

  Future<DirectUploadResult> uploadFile({
    required String filePath,
    String? filename,
    String? type,
    String? title,
    String? description,
    String? assetableType,
    String? assetableId,
    int? durationSecs,
    String? contentType,
    void Function(double progress)? onProgress,
    bool Function()? isCanceled,
  }) async {
    final file = File(filePath);
    if (!await file.exists()) {
      return const DirectUploadResult(error: 'File not found', statusCode: 400);
    }

    final fileSize = await file.length();
    if (fileSize <= 0) {
      return const DirectUploadResult(error: 'File is empty', statusCode: 422);
    }

    final cleanName = (filename != null && filename.trim().isNotEmpty)
        ? filename.trim()
        : (file.uri.pathSegments.isNotEmpty
            ? file.uri.pathSegments.last
            : 'upload.bin');

    final initPayload = <String, dynamic>{
      AssetKeys.filename: cleanName,
      AssetKeys.sizeBytes: fileSize,
      if (contentType != null && contentType.isNotEmpty)
        AssetKeys.contentType: contentType,
      if (type != null && type.isNotEmpty) AssetKeys.type: type,
      if (title != null && title.isNotEmpty) AssetKeys.title: title,
      if (description != null && description.isNotEmpty)
        AssetKeys.description: description,
      if (assetableType != null && assetableType.isNotEmpty)
        AssetKeys.assetableType: assetableType,
      if (assetableId != null && assetableId.isNotEmpty)
        AssetKeys.assetableId: assetableId,
      AssetKeys.durationSecs: ?durationSecs,
    };

    final initUrl = ServerRoutes.assetUploadsInit;
    final initResponse = await _api.post<dynamic>(
      initUrl,
      initPayload,
      showLoading: false,
    );

    if (initResponse.statusCode == HttpStatus.notImplemented) {
      return const DirectUploadResult(unsupported: true, statusCode: 501);
    }

    final parsedInit = _api.parseRecord<Map<String, dynamic>>(
      initResponse,
      (map) => map,
    );
    final initData = parsedInit.data;
    if (!parsedInit.success || initData == null) {
      return DirectUploadResult(
        response: _errorApiResponse(parsedInit),
        error: parsedInit.message,
        statusCode: parsedInit.statusCode,
      );
    }

    final rawAsset = initData[AssetKeys.asset];
    final assetId = rawAsset is Map ? rawAsset[ApiKeys.id]?.toString() ?? '' : '';
    final rawUpload = initData[AssetKeys.upload];
    if (assetId.isEmpty || rawUpload is! Map) {
      return const DirectUploadResult(
        error: 'Malformed direct upload response',
        statusCode: 500,
      );
    }

    final strategy =
        rawUpload[AssetKeys.strategy]?.toString() ?? DirectUploadStrategy.single;
    final signedContentType =
        rawUpload[AssetKeys.contentType]?.toString().trim();
    final effectiveContentType =
        (signedContentType != null && signedContentType.isNotEmpty)
            ? signedContentType
            : contentType;
    final partSize = (rawUpload[AssetKeys.partSize] as num?)?.toInt() ?? fileSize;
    final totalParts =
        (rawUpload[AssetKeys.totalParts] as num?)?.toInt() ?? 1;

    final presignedUrls = <int, String>{};
    _absorbPartUrls(rawUpload[AssetKeys.parts], presignedUrls);

    final completedParts = <Map<String, dynamic>>[];
    var uploadedBytes = 0;

    for (var partNumber = 1; partNumber <= totalParts; partNumber++) {
      if (isCanceled?.call() == true) {
        await abortUpload(assetId);
        return const DirectUploadResult(canceled: true);
      }

      if (!presignedUrls.containsKey(partNumber)) {
        final batchEnd = (partNumber + 24).clamp(partNumber, totalParts);
        final batch = [for (var p = partNumber; p <= batchEnd; p++) p];
        final signed = await _fetchMorePartUrls(assetId, batch);
        if (signed == null) {
          await abortUpload(assetId);
          return const DirectUploadResult(
            error: 'Failed to sign upload parts',
            statusCode: 500,
          );
        }
        presignedUrls.addAll(signed);
      }

      final start = (partNumber - 1) * partSize;
      final end = (start + partSize).clamp(0, fileSize);
      final chunkBytes = end - start;

      String? etag;
      for (var attempt = 1; attempt <= maxPartAttempts; attempt++) {
        if (isCanceled?.call() == true) {
          await abortUpload(assetId);
          return const DirectUploadResult(canceled: true);
        }

        final url = presignedUrls[partNumber];
        if (url == null || url.isEmpty) {
          final signed = await _fetchMorePartUrls(assetId, [partNumber]);
          if (signed == null || !signed.containsKey(partNumber)) break;
          presignedUrls.addAll(signed);
        }

        try {
          etag = await _uploadSlice(
            url: presignedUrls[partNumber]!,
            file: file,
            start: start,
            end: end,
            contentType:
                strategy == DirectUploadStrategy.single
                    ? effectiveContentType
                    : null,
            onBytes: (sent) {
              if (onProgress != null && fileSize > 0) {
                final fraction = (uploadedBytes + sent) / fileSize;
                onProgress(fraction.clamp(0.0, 0.98));
              }
            },
          );
          break;
        } catch (error, stackTrace) {
          debugPrint(
            '⚠️ [DirectUpload] part $partNumber attempt $attempt failed: $error',
          );
          presignedUrls.remove(partNumber);
          if (attempt == maxPartAttempts) {
            await abortUpload(assetId);
            return DirectUploadResult(
              error: ApiService.sanitizeTransportMessage(error.toString()),
              statusCode: 503,
              stackTrace: stackTrace,
            );
          }
          await Future<void>.delayed(Duration(milliseconds: 250 * attempt));
        }
      }

      uploadedBytes += chunkBytes;
      if (onProgress != null && fileSize > 0) {
        onProgress((uploadedBytes / fileSize).clamp(0.0, 0.99));
      }

      if (strategy == DirectUploadStrategy.multipart) {
        if (etag == null || etag.isEmpty) {
          await abortUpload(assetId);
          return const DirectUploadResult(
            error: 'Missing ETag for uploaded part',
            statusCode: 502,
          );
        }
        completedParts.add({
          AssetKeys.partNumber: partNumber,
          AssetKeys.etag: etag,
        });
      }
    }

    if (isCanceled?.call() == true) {
      await abortUpload(assetId);
      return const DirectUploadResult(canceled: true);
    }

    final completeResponse = await _api.post<dynamic>(
      ServerRoutes.assetUploadComplete(assetId),
      strategy == DirectUploadStrategy.multipart
          ? {AssetKeys.parts: completedParts}
          : const <String, dynamic>{},
      showLoading: false,
    );
    final parsedComplete = _api.parseRecord<AssetModel>(
      completeResponse,
      AssetModel.fromJson,
    );

    if (!parsedComplete.success || parsedComplete.data == null) {
      return DirectUploadResult(
        response: parsedComplete,
        error: parsedComplete.message,
        statusCode: parsedComplete.statusCode,
      );
    }

    onProgress?.call(1.0);
    return DirectUploadResult(
      asset: parsedComplete.data,
      response: parsedComplete,
      statusCode: parsedComplete.statusCode,
    );
  }

  Future<void> abortUpload(String assetId) async {
    if (assetId.isEmpty) return;
    try {
      await _api.delete<dynamic>(
        ServerRoutes.assetUploadAbort(assetId),
        showLoading: false,
      );
    } catch (_) {}
  }

  void _absorbPartUrls(dynamic rawParts, Map<int, String> target) {
    if (rawParts is! List) return;
    for (final entry in rawParts) {
      if (entry is! Map) continue;
      final number = (entry[AssetKeys.partNumber] as num?)?.toInt();
      final url = entry[AssetKeys.url]?.toString() ?? '';
      if (number != null && number > 0 && url.isNotEmpty) {
        target[number] = url;
      }
    }
  }

  Future<Map<int, String>?> _fetchMorePartUrls(
    String assetId,
    List<int> partNumbers,
  ) async {
    final response = await _api.post<dynamic>(
      ServerRoutes.assetUploadParts(assetId),
      {AssetKeys.partNumbers: partNumbers},
      showLoading: false,
    );
    final parsed = _api.parseRecord<Map<String, dynamic>>(
      response,
      (map) => map,
    );
    if (!parsed.success || parsed.data == null) return null;

    final urls = <int, String>{};
    _absorbPartUrls(parsed.data![AssetKeys.parts], urls);
    return urls.isEmpty ? null : urls;
  }

  Future<String?> _uploadSlice({
    required String url,
    required File file,
    required int start,
    required int end,
    String? contentType,
    void Function(int sentBytes)? onBytes,
  }) async {
    if (_putPartOverride != null) {
      return _putPartOverride(
        url: url,
        file: file,
        start: start,
        end: end,
        contentType: contentType,
        onBytes: onBytes,
      );
    }

    final ownsClient = _httpClient == null;
    final client = _httpClient ?? HttpClient();
    client.connectionTimeout = const Duration(seconds: 20);
    try {
      final request = await client.openUrl('PUT', Uri.parse(url));
      final length = end - start;
      request.contentLength = length;
      if (contentType != null && contentType.isNotEmpty) {
        request.headers.set(HttpHeaders.contentTypeHeader, contentType);
      }

      var sent = 0;
      final stream = file.openRead(start, end);
      await for (final chunk in stream) {
        request.add(chunk);
        sent += chunk.length;
        onBytes?.call(sent);
      }

      final response = await request.close().timeout(const Duration(minutes: 3));
      var body = '';
      try {
        body = await utf8.decodeStream(response);
      } catch (_) {
        body = '';
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException(
          'S3 PUT failed (${response.statusCode}): $body',
          uri: Uri.parse(url),
        );
      }
      return response.headers.value(HttpHeaders.etagHeader);
    } finally {
      if (ownsClient) {
        client.close();
      }
    }
  }

  ApiResponse<AssetModel> _errorApiResponse(ApiResponse<Map<String, dynamic>> raw) {
    return ApiResponse.error(
      message: raw.message,
      statusCode: raw.statusCode,
      error: raw.error,
      meta: raw.meta,
    );
  }
}
