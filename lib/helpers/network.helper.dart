// lib/helpers/network.helper.dart
import 'package:get/get.dart';
import 'package:rexone_mobile/design/components/app_snackbar.dart';
import 'package:rexone_mobile/locales/app_locales.dart';
import 'package:rexone_mobile/services/api.service.dart';
import 'package:rexone_mobile/services/network.service.dart';

/// Returns true when the device reports an active network interface (or when
/// [NetworkService] is not registered, such as in isolated unit tests).
bool isDeviceOnline() {
  if (!Get.isRegistered<NetworkService>()) return true;
  return Get.find<NetworkService>().isOnline.value;
}

/// Returns true if the device is online; otherwise shows a clear offline and
/// VPN alert snackbar and returns false so online-only actions fail calmly
/// before making network requests.
bool requireOnline({String? message}) {
  if (isDeviceOnline()) return true;
  AppSnackbar.warning(message ?? AppLocales.common.offlineFeatureAlert.tr);
  return false;
}

/// Maps offline, timeout, TLS, gateway, and VPN/firewall errors to a calm
/// localized prompt asking the user to check their internet connection or VPN.
String friendlyNetworkError(
  Object? error, {
  int? statusCode,
  String? fallback,
}) {
  if (!isDeviceOnline() ||
      ApiService.isTransportError(error, statusCode: statusCode)) {
    return AppLocales.common.connectionInterrupted.tr;
  }
  final raw = error?.toString().trim() ?? '';
  if (raw.isEmpty) {
    return fallback ??
        (statusCode != null
            ? ApiService.sanitizeTransportMessage(null, statusCode: statusCode)
            : AppLocales.common.connectionInterrupted.tr);
  }
  final sanitized = ApiService.sanitizeTransportMessage(
    raw,
    statusCode: statusCode,
  );
  if (sanitized == AppLocales.common.connectionInterrupted.tr) {
    return sanitized;
  }
  return fallback ?? sanitized;
}
