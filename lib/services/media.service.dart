import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/helpers/helpers.dart';
import 'package:rexone_mobile/models/models.dart';
import 'package:rexone_mobile/routes/routes.dart';
import 'package:rexone_mobile/services/api.service.dart';
import 'package:rexone_mobile/services/direct_upload.service.dart';

/// Shared media client - upload, paginated asset listing, and playback URLs.
class MediaService extends GetxService {
  late final ApiService _api;
  late final DirectUploadService _directUpload;
  final Map<String, MediaPlaybackModel> _playbackCache = {};
  final Map<String, String> _subtitleBodyCache = {};
  final GetConnect _subtitleClient = GetConnect();

  @override
  void onInit() {
    super.onInit();
    _api = Get.find<ApiService>();
    _directUpload = DirectUploadService(api: _api);
  }

  void clearPlaybackCache({String? assetId}) {
    if (assetId == null) {
      _playbackCache.clear();
      _subtitleBodyCache.clear();
      return;
    }
    _playbackCache.remove(assetId);
  }

  /// Uploads a local file via direct-to-Garage S3 presigned URLs, falling back
  /// cleanly to `POST /v1/assets/uploads` when the backend returns HTTP 501.
  Future<ApiResponse<AssetModel>> uploadImage({
    required String filePath,
    String? filename,
    String? type,
    String? assetableType,
    String? assetableId,
    int? durationSecs,
    String? folder,
    String? title,
    String? description,
    void Function(double progress)? onProgress,
    bool Function()? isCanceled,
    bool showLoading = true,
  }) =>
      uploadFile(
        filePath: filePath,
        filename: filename,
        type: type,
        assetableType: assetableType,
        assetableId: assetableId,
        durationSecs: durationSecs,
        folder: folder,
        title: title,
        description: description,
        onProgress: onProgress,
        isCanceled: isCanceled,
        showLoading: showLoading,
      );

  /// Uploads any media or document file directly to object storage in chunks
  /// with automatic fallback to `POST /v1/assets/uploads` when unsupported.
  Future<ApiResponse<AssetModel>> uploadFile({
    required String filePath,
    String? filename,
    String? type,
    String? assetableType,
    String? assetableId,
    int? durationSecs,
    String? folder,
    String? title,
    String? description,
    void Function(double progress)? onProgress,
    bool Function()? isCanceled,
    bool showLoading = true,
  }) async {
    final direct = await _directUpload.uploadFile(
      filePath: filePath,
      filename: filename,
      type: type,
      title: title,
      description: description,
      assetableType: assetableType,
      assetableId: assetableId,
      durationSecs: durationSecs,
      onProgress: onProgress,
      isCanceled: isCanceled,
    );
    if (!direct.unsupported) {
      if (direct.response != null) return direct.response!;
      if (direct.success) {
        return ApiResponse.success(
          data: direct.asset,
          message: 'Asset uploaded',
          statusCode: direct.statusCode ?? 200,
        );
      }
      return ApiResponse.error(
        message: direct.error ?? 'Upload failed',
        statusCode: direct.statusCode ?? 500,
        error: direct.error,
      );
    }

    final file = File(filePath);
    final bytes = await file.readAsBytes();
    final name = filename ?? file.uri.pathSegments.last;

    final form = FormData({
      AssetKeys.file: MultipartFile(bytes, filename: name),
      AssetKeys.type: ?type,
      AssetKeys.title: ?title,
      AssetKeys.description: ?description,
      AssetKeys.assetableType: ?assetableType,
      AssetKeys.assetableId: ?assetableId,
      if (durationSecs != null) AssetKeys.durationSecs: durationSecs.toString(),
      AssetKeys.folder: ?folder,
    });

    final response = await _api.postMultipart(
      ServerRoutes.uploadAsset,
      form,
      showLoading: showLoading,
    );

    return _api.parseRecord<AssetModel>(
      response,
      AssetModel.fromJson,
    );
  }

  /// Lists paginated assets from `GET /v1/assets`.
  /// [type] is omitted from the query when null or empty.
  Future<PaginatedResponse<AssetModel>> getAssets({
    String? type,
    int page = 1,
    int limit = 10,
  }) async {
    final query = <String, dynamic>{
      ApiKeys.page: page.toString(),
      ApiKeys.limit: limit.toString(),
    };
    if (type != null && type.isNotEmpty) {
      query[AssetKeys.type] = type;
    }

    final response = await _api.get(
      ServerRoutes.assets,
      query: query,
      showLoading: false,
    );

    return _api.parsePagyList<AssetModel>(
      response,
      AssetModel.fromJson,
    );
  }

  /// Resolves a signed playback URL from `GET /v1/assets/:id/playback`.
  /// Results are cached until [MediaPlaybackModel.isNearExpiry].
  Future<ApiResponse<MediaPlaybackModel>> getAssetPlayback(
    String assetId,
  ) async {
    if (assetId.isEmpty) {
      return ApiResponse.error(message: 'Invalid asset id', statusCode: 400);
    }

    final cached = _playbackCache[assetId];
    if (cached != null && !cached.isNearExpiry) {
      return ApiResponse.success(
        data: cached,
        message: 'Playback ready',
        statusCode: 200,
      );
    }

    final response = await _api.get(
      ServerRoutes.assetPlayback(assetId),
      showLoading: false,
    );

    final parsed = _api.parseRecord<MediaPlaybackModel>(
      response,
      MediaPlaybackModel.fromJson,
    );

    final playback = parsed.data;
    if (parsed.success &&
        playback != null &&
        playback.url.isNotEmpty) {
      _playbackCache[assetId] = playback;
    } else if (cached != null && cached.isNearExpiry) {
      // Refetch failed or returned unusable data - drop the stale entry.
      _playbackCache.remove(assetId);
    }

    return parsed;
  }

  /// Loads SRT/VTT or other UTF-8 text from a local path or signed network URL.
  /// Network responses are cached by normalized URL for the session.
  Future<String?> fetchTextBody(String url) => fetchSubtitleBody(url);

  /// Loads SRT/VTT body from a local path or signed network URL.
  /// Network responses are cached by normalized URL for the session.
  Future<String?> fetchSubtitleBody(String url) async {
    if (url.isEmpty) return null;

    final uri = Uri.tryParse(url);
    if (uri != null && uri.scheme == 'file') {
      return _readLocalSubtitle(uri.toFilePath());
    }

    if (!url.contains('://')) {
      return _readLocalSubtitle(url);
    }

    final normalizedUrl = UrlHelper.normalize(url);
    final cached = _subtitleBodyCache[normalizedUrl];
    if (cached != null) return cached;

    final headers = UrlHelper.headersFor(normalizedUrl);
    final response = await _subtitleClient.get(
      normalizedUrl,
      headers: headers.isEmpty ? null : headers,
    );
    if (!response.isOk) {
      debugPrint(
        '❌ [MediaService] Subtitle fetch ${response.statusCode}: '
        '$normalizedUrl',
      );
      return null;
    }

    final body = response.bodyString;
    if (body == null || body.trim().isEmpty) return null;
    _subtitleBodyCache[normalizedUrl] = body;
    return body;
  }

  Future<String?> _readLocalSubtitle(String path) async {
    final cached = _subtitleBodyCache[path];
    if (cached != null) return cached;

    final file = File(path);
    if (!await file.exists()) return null;
    final body = await file.readAsString();
    if (body.trim().isEmpty) return null;
    _subtitleBodyCache[path] = body;
    return body;
  }
}
