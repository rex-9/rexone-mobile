// lib/modules/payment/controllers/checkout.controller.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/helpers/network.helper.dart';

import 'payment.controller.dart';

class CheckoutController extends GetxController {
  late final WebViewController webController;
  final RxBool isLoading = true.obs;
  final RxString loadError = ''.obs;

  late final String checkoutUrl;
  String? _sessionId;
  bool _hasLoadedOnce = false;
  bool _isClosing = false;
  Timer? _loadingTimeout;

  @override
  void onInit() {
    super.onInit();
    checkoutUrl = Get.arguments?['url'] as String? ?? '';
    _sessionId = Get.arguments?[PaymentKeys.sessionId]?.toString();

    _loadingTimeout = Timer(const Duration(seconds: 10), () {
      if (!isClosed) {
        _hasLoadedOnce = true;
        isLoading.value = false;
      }
    });

    webController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (!isClosed) {
              loadError.value = '';
              if (!_hasLoadedOnce) {
                isLoading.value = true;
              }
            }
          },
          onPageFinished: (_) => _markLoaded(),
          onWebResourceError: (WebResourceError error) {
            if (error.isForMainFrame ?? true) {
              _markFailed(error.description);
            }
          },
          onHttpError: (HttpResponseError error) {
            final statusCode = error.response?.statusCode ?? 0;
            final requestUri = error.request?.uri.toString();
            if (statusCode >= 400 &&
                !_hasLoadedOnce &&
                (requestUri == null || requestUri == checkoutUrl)) {
              _markFailed('HTTP $statusCode');
            } else {
              _markLoaded();
            }
          },
          onNavigationRequest: (NavigationRequest request) {
            if (!request.isMainFrame) {
              return NavigationDecision.navigate;
            }
            final match = _matchReturnUrl(request.url);
            if (match != null) {
              _completeAndClose(
                status: match.status,
                sessionId: match.sessionId ?? _sessionId,
              );
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      );

    if (checkoutUrl.isNotEmpty) {
      webController.loadRequest(Uri.parse(checkoutUrl));
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_isClosing && !isClosed) {
          _isClosing = true;
          Get.back();
        }
      });
    }
  }

  ({String status, String? sessionId})? _matchReturnUrl(String rawUrl) {
    final uri = Uri.tryParse(rawUrl);
    final path = uri?.path.toLowerCase() ?? '';
    final scheme = uri?.scheme.toLowerCase() ?? '';
    final host = uri?.host.toLowerCase() ?? '';

    final isCustomSchemeReturn =
        scheme == NotificationConstants.appUrlScheme &&
        (host == 'payment' || path == '/payment');
    final isKnownPathReturn =
        path == '/payment/success' ||
        path == '/payment/cancel' ||
        path == '/success' ||
        path == '/cancel' ||
        path == '/payment/mobile-return';
    final isLocalDevReturn =
        rawUrl.contains('localhost:4000') ||
        rawUrl.contains('localhost:3000/payment');

    if (!isCustomSchemeReturn && !isKnownPathReturn && !isLocalDevReturn) {
      return null;
    }

    final queryStatus = uri?.queryParameters['status']?.toLowerCase();
    final isCancel =
        queryStatus == 'cancel' ||
        path.endsWith('/cancel') ||
        path == '/cancel';
    final returnedSessionId = uri?.queryParameters[PaymentKeys.sessionId]?.trim();

    return (
      status: isCancel ? 'cancel' : 'success',
      sessionId: (returnedSessionId != null && returnedSessionId.isNotEmpty)
          ? returnedSessionId
          : null,
    );
  }

  void _completeAndClose({required String status, String? sessionId}) {
    if (_isClosing || isClosed) return;
    _isClosing = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!isClosed) {
        Get.back();
      }
      if (Get.isRegistered<PaymentController>()) {
        unawaited(
          Get.find<PaymentController>().handleCheckoutReturn(
            status: status,
            sessionId: sessionId,
          ),
        );
      }
    });
  }

  Future<void> retry() async {
    if (checkoutUrl.isEmpty || isClosed) return;
    loadError.value = '';
    isLoading.value = true;
    await webController.loadRequest(Uri.parse(checkoutUrl));
  }

  Future<void> openInBrowser() async {
    final uri = Uri.tryParse(checkoutUrl);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _markLoaded() {
    _loadingTimeout?.cancel();
    _hasLoadedOnce = true;
    if (!isClosed) {
      isLoading.value = false;
    }
  }

  void _markFailed(String message) {
    _loadingTimeout?.cancel();
    _hasLoadedOnce = true;
    if (!isClosed) {
      isLoading.value = false;
      final trimmed = message.trim();
      loadError.value = trimmed.isNotEmpty
          ? friendlyNetworkError(trimmed, fallback: trimmed)
          : AppLocales.payment.invalidCheckout.tr;
    }
  }

  @override
  void onClose() {
    _loadingTimeout?.cancel();
    super.onClose();
  }
}
