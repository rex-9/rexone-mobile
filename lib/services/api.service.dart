// lib/services/api.service.dart
import 'dart:async';
import 'dart:io';

import 'package:get/get.dart';
import 'package:get/get_connect/http/src/request/request.dart';
import 'package:rexone_mobile/config/config.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/design/design.dart';
import 'package:rexone_mobile/helpers/date_time.helper.dart';
import 'package:rexone_mobile/models/api_response.model.dart';
import 'package:rexone_mobile/models/pagination.model.dart';
import 'package:rexone_mobile/routes/routes.dart';
import 'package:rexone_mobile/services/storage.service.dart';

import '../modules/auth/auth.dart';
import '../modules/setting/setting.dart';

class ApiService extends GetConnect {
  static const String sessionReplacedError = 'Active session not found';

  static final RegExp _rawTransportErrorRegex = RegExp(
    r'SocketException|TimeoutException|HandshakeException|TlsException|'
    r'ClientException|HttpException|WebSocketException|CERTIFICATE_VERIFY_FAILED|'
    r'connection timed out|Failed host lookup|Connection reset by peer|'
    r'Connection refused|Connection closed|Network is unreachable|'
    r'No route to host|Broken pipe|Software caused connection abort|'
    r'OS Error|Future not completed|ERR_INTERNET_DISCONNECTED|'
    r'ERR_NAME_NOT_RESOLVED|ERR_CONNECTION_|NSURLErrorDomain|errno',
    caseSensitive: false,
  );

  /// Returns true when an error or HTTP status code represents a transport,
  /// offline, timeout, DNS, TLS, gateway, or VPN/firewall connectivity failure.
  static bool isTransportError(Object? error, {int? statusCode}) {
    if (statusCode == 0 ||
        statusCode == 502 ||
        statusCode == 503 ||
        statusCode == 504) {
      return true;
    }
    if (error is SocketException ||
        error is TimeoutException ||
        error is HandshakeException ||
        error is TlsException ||
        error is HttpException) {
      return true;
    }
    if (error != null && _rawTransportErrorRegex.hasMatch(error.toString())) {
      return true;
    }
    return false;
  }

  /// Replaces low-level Dart/socket transport strings with a calm user-facing
  /// internet connection and VPN notice while preserving real backend
  /// validation messages.
  static String sanitizeTransportMessage(String? raw, {int? statusCode}) {
    if (statusCode == 0 ||
        statusCode == 502 ||
        statusCode == 503 ||
        statusCode == 504) {
      return AppLocales.common.connectionInterrupted.tr;
    }
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) {
      return statusCode != null
          ? HttpStatusMap.getMessage(statusCode)
          : AppLocales.common.connectionInterrupted.tr;
    }
    if (_rawTransportErrorRegex.hasMatch(trimmed)) {
      return AppLocales.common.connectionInterrupted.tr;
    }
    return trimmed;
  }

  @override
  void onInit() {
    super.onInit();
    _setupHttpClient();
    _setupInterceptors();
  }

  void _setupHttpClient() {
    httpClient.baseUrl = AppConfig.apiBaseUrl;
    httpClient.timeout = Design.timers.apiTimeout;
    httpClient.defaultContentType = AppConstants.contentTypeJson;
  }

  void _setupInterceptors() {
    httpClient.addRequestModifier<dynamic>((request) async {
      request.headers[AuthHeaders.accept] = AppConstants.contentTypeJson;
      final isMultipart = request.headers[AuthHeaders.multipart] == 'true';
      if (!isMultipart) {
        request.headers[AuthHeaders.contentType] = AppConstants.contentTypeJson;
      } else {
        request.headers.remove(AuthHeaders.contentType);
      }
      request.headers[AuthHeaders.platform] = AppConstants.currentPlatform;
      String apiLocale = 'en';
      if (Get.isRegistered<SettingController>()) {
        final code = Get.find<SettingController>().localeCode.value;
        apiLocale = code.split('_').first.toLowerCase();
      } else if (Get.isRegistered<StorageService>()) {
        final code = Get.find<StorageService>().getLocaleCode() ?? 'en_US';
        apiLocale = code.split('_').first.toLowerCase();
      }
      request.headers[AuthHeaders.locale] = apiLocale;
      request.headers[AuthHeaders.acceptLanguage] = apiLocale;
      request.headers[AuthHeaders.timezoneOffset] = AppDateTime.isoOffset;
      String token = '';
      if (Get.isRegistered<AuthController>()) {
        token = Get.find<AuthController>().authToken.value;
      }
      if (token.isEmpty && Get.isRegistered<StorageService>()) {
        token = Get.find<StorageService>().getToken() ?? '';
      }
      if (token.isNotEmpty) {
        request.headers[AuthHeaders.authorization] =
            '${AppConstants.bearerPrefix}$token';
      }
      return request;
    });

    httpClient.addResponseModifier((request, response) {
      _handleSessionExpiry(request, response);
      return response;
    });
  }

  Future<Response<T>> _withLoading<T>(
    Future<Response<T>> Function() fn,
    bool showLoading,
  ) async {
    if (showLoading) _showLoading();
    try {
      return await fn();
    } finally {
      if (showLoading) _hideLoading();
    }
  }

  @override
  Future<Response<T>> get<T>(
    String url, {
    String? contentType,
    Decoder<T>? decoder,
    Map<String, String>? headers,
    Map<String, dynamic>? query,
    bool showLoading = true,
  }) async {
    return _withLoading(
      () => super.get(
        url,
        contentType: contentType,
        decoder: decoder,
        headers: headers,
        query: query,
      ),
      showLoading,
    );
  }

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
    return _withLoading(
      () => super.post(
        url,
        body,
        contentType: contentType,
        decoder: decoder,
        headers: headers,
        query: query,
        uploadProgress: uploadProgress,
      ),
      showLoading,
    );
  }

  Future<Response<T>> postMultipart<T>(
    String url,
    FormData form, {
    bool showLoading = false,
    Progress? uploadProgress,
  }) async {
    return _withLoading(
      () => super.post(
        url,
        form,
        headers: {AuthHeaders.multipart: 'true'},
        uploadProgress: uploadProgress,
      ),
      showLoading,
    );
  }

  @override
  Future<Response<T>> put<T>(
    String url,
    dynamic body, {
    String? contentType,
    Decoder<T>? decoder,
    Map<String, String>? headers,
    Map<String, dynamic>? query,
    Progress? uploadProgress,
    bool showLoading = true,
  }) async {
    return _withLoading(
      () => super.put(
        url,
        body,
        contentType: contentType,
        decoder: decoder,
        headers: headers,
        query: query,
        uploadProgress: uploadProgress,
      ),
      showLoading,
    );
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
    return _withLoading(
      () => super.delete(
        url,
        contentType: contentType,
        decoder: decoder,
        headers: headers,
        query: query,
      ),
      showLoading,
    );
  }

  void _showLoading() => AppLoading.show();
  void _hideLoading() => AppLoading.hide();

  // ===== RECORD & LIST PARSERS =====

  /// Flattens a Rails JSON:API `{id, type, attributes}` map into a flat map.
  static Map<String, dynamic> flattenRecord(dynamic data) {
    if (data is! Map) return const {};
    final map = Map<String, dynamic>.from(data);
    if (map[ApiKeys.attributes] is Map) {
      final attributes = Map<String, dynamic>.from(
        map[ApiKeys.attributes] as Map,
      );
      if (map[ApiKeys.id] != null) {
        attributes[ApiKeys.id] = map[ApiKeys.id].toString();
      }
      return attributes;
    }
    return map;
  }

  /// Parses a single record response into [ApiResponse<T>].
  /// Deterministically flattens JSON:API `{id, type, attributes}` records.
  ApiResponse<T> parseRecord<T>(
    Response response, [
    T Function(Map<String, dynamic> json)? fromJson,
  ]) {
    final body = response.body is Map
        ? Map<String, dynamic>.from(response.body as Map)
        : <String, dynamic>{};
    final status = body[ApiKeys.status] is Map
        ? Map<String, dynamic>.from(body[ApiKeys.status] as Map)
        : <String, dynamic>{};
    final statusCode =
        status[ApiKeys.code] as int? ?? response.statusCode ?? 0;
    final data = body[ApiKeys.data];
    final meta = body[ApiKeys.meta] is Map
        ? Map<String, dynamic>.from(body[ApiKeys.meta] as Map)
        : null;

    final T? parsedData = (fromJson != null && data is Map)
        ? fromJson(flattenRecord(data))
        : (data is T ? data : null);

    if (response.hasError || !(status[ApiKeys.success] as bool? ?? false)) {
      // Optional: Log API errors to analytics
      // try {
      //   final analytics = Get.find<AnalyticsService>();
      //   analytics.logError(
      //     status['error'] as String? ??
      //         response.statusText ??
      //         'Unknown API error',
      //     context: response.url?.path ?? 'api_call',
      //   );
      // } catch (_) {
      //   // Analytics not initialized, ignore
      // }
      return ApiResponse.error(
        message: sanitizeTransportMessage(
          status[ApiKeys.error] as String? ??
              status[ApiKeys.message] as String? ??
              response.statusText,
          statusCode: statusCode,
        ),
        statusCode: statusCode,
        data: parsedData,
        error: status[ApiKeys.error] as String?,
        meta: meta,
      );
    }

    return ApiResponse.success(
      message:
          status[ApiKeys.message] as String? ??
          HttpStatusMap.getMessage(statusCode),
      statusCode: statusCode,
      data: parsedData,
      meta: meta,
    );
  }

  /// Parses a paginated collection response into [PaginatedResponse<T>].
  /// Automatically flattens each JSON:API record in `data`.
  PaginatedResponse<T> parsePagyList<T>(
    Response response,
    T Function(Map<String, dynamic> data) fromJson,
  ) {
    final body = response.body is Map
        ? Map<String, dynamic>.from(response.body as Map)
        : <String, dynamic>{};
    final status = body[ApiKeys.status] is Map
        ? Map<String, dynamic>.from(body[ApiKeys.status] as Map)
        : <String, dynamic>{};
    final statusCode =
        status[ApiKeys.code] as int? ?? response.statusCode ?? 0;
    final data = body[ApiKeys.data];
    final meta = body[ApiKeys.meta];

    final isSuccess =
        (status[ApiKeys.success] as bool? ?? false) && !response.hasError;
    final rawMsg =
        status[ApiKeys.message] as String? ??
        status[ApiKeys.error] as String? ??
        response.statusText;
    final msg = isSuccess
        ? (rawMsg ?? HttpStatusMap.getMessage(statusCode))
        : sanitizeTransportMessage(rawMsg, statusCode: statusCode);

    final List<T> records = [];
    if (data is List) {
      for (final item in data) {
        if (item is Map) {
          records.add(fromJson(flattenRecord(item)));
        }
      }
    }

    PaginationMeta? pagination;
    if (meta is Map && meta[ApiKeys.pagination] is Map) {
      pagination = PaginationMeta.fromJson(
        Map<String, dynamic>.from(meta[ApiKeys.pagination] as Map),
      );
    }

    return PaginatedResponse<T>(
      records: records,
      pagination: pagination,
      message: msg,
      statusCode: statusCode,
      success: isSuccess && !response.hasError,
    );
  }

  // ===== PRIVATE HELPERS =====

  void _handleSessionExpiry(Request request, Response response) {
    if (response.statusCode == HttpStatus.unauthorized) {
      if (Get.isRegistered<AuthController>()) {
        final authController = Get.find<AuthController>();
        final serverError = _bodyError(response.body);
        final isSessionReplaced = serverError == sessionReplacedError;
        final isAuthRoute =
            request.url.path.contains(ServerRoutes.signIn) ||
            request.url.path.contains(ServerRoutes.signUp) ||
            request.url.path.contains(ServerRoutes.peekUser);

        if (!isAuthRoute &&
            (authController.isLoggedIn.value ||
                authController.authToken.value.isNotEmpty)) {
          authController.handleSessionExpired(replaced: isSessionReplaced);
        }
      }
    }
  }

  String? _bodyError(dynamic body) {
    if (body is Map) {
      final status = body[ApiKeys.status];
      if (status is Map) return status[ApiKeys.error] as String?;
    }
    return null;
  }
}
