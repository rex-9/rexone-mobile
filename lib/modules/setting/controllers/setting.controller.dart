import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:rexone_mobile/design/design.dart';
import 'package:rexone_mobile/helpers/helpers.dart';
import 'package:rexone_mobile/routes/server.routes.dart';
import '../../../services/api.service.dart';
import '../../../services/storage.service.dart';
import '../../../locales/app_translations.dart';
import 'package:rexone_mobile/constants/constants.dart';
import '../../payment/services/iap.service.dart';

/// Theme + locale + public runtime settings, persisted with GetStorage.
class SettingController extends GetxController {
  final StorageService _storage = Get.find();

  // ===== OBSERVABLES =====
  var isDarkMode = false.obs; // true = dark, false = light
  var localeCode = 'en_US'.obs; // e.g. 'en_US', 'es_ES', 'my_MM'
  var appVersion = ''.obs; // e.g. '1.0.0'
  final RxBool iapIosEnabled = false.obs;
  final RxBool iapAndroidEnabled = false.obs;

  PaymentRuntimeFlags _readPaymentRuntimeFlags() => PaymentRuntimeFlags(
    iapIosEnabled: iapIosEnabled.value,
    iapAndroidEnabled: iapAndroidEnabled.value,
  );

  // ===== THEME MODE =====
  ThemeMode get themeMode =>
      isDarkMode.value ? ThemeMode.dark : ThemeMode.light;

  IconData get themeIcon =>
      isDarkMode.value ? Design.icons.darkMode : Design.icons.lightMode;

  String get themeLabel => isDarkMode.value ? 'Dark' : 'Light';

  // ===== LOCALE =====
  Locale get locale {
    final parts = localeCode.value.split('_');
    return Locale(parts[0], parts.length > 1 ? parts[1] : '');
  }

  String get currentLanguageName =>
      AppTranslations.supportedLocales[localeCode.value] ?? 'English';

  List<MapEntry<String, String>> get supportedLocales =>
      AppTranslations.supportedLocales.entries.toList();

  // ===== INIT =====
  @override
  void onInit() {
    super.onInit();
    Get.addTranslations(AppTranslations().keys);
    PaymentConfig.bindRuntimeFlags(_readPaymentRuntimeFlags);
    final savedTheme = _storage.getThemeName();
    isDarkMode.value = savedTheme == EThemePreference.dark.name;
    localeCode.value = _storage.getLocaleCode() ?? 'en_US';
    _loadAppVersion();
    unawaited(refreshPublicSettings());
  }

  @override
  void onClose() {
    PaymentConfig.unbindRuntimeFlags(_readPaymentRuntimeFlags);
    super.onClose();
  }

  /// Hydrates public runtime configuration from `GET /v1/settings/public`.
  /// Safe defaults remain active while offline or before initial hydration.
  Future<void> refreshPublicSettings() async {
    if (!Get.isRegistered<ApiService>()) return;
    try {
      final response = await Get.find<ApiService>().get(
        ServerRoutes.publicSettings,
        showLoading: false,
      );
      if (response.statusCode == 200 && response.body is Map) {
        final body = response.body as Map;
        final payload = body['data'];
        if (payload is Map) {
          applyPublicSettings(Map<String, dynamic>.from(payload));
        }
      }
    } catch (error) {
      debugPrint('⚙️ [SettingController] public settings failed: $error');
    }
  }

  /// Applies public runtime settings fetched from `GET /v1/settings/public`.
  void applyPublicSettings(Map<String, dynamic>? data) {
    if (data == null) return;

    bool? parseBool(dynamic raw) {
      if (raw is bool) return raw;
      final text = raw?.toString().trim().toLowerCase();
      if (text == 'true') return true;
      if (text == 'false') return false;
      return null;
    }

    final iosEnabled = parseBool(data[PaymentKeys.iapIosEnabled]);
    if (iosEnabled != null) iapIosEnabled.value = iosEnabled;

    final androidEnabled = parseBool(data[PaymentKeys.iapAndroidEnabled]);
    if (androidEnabled != null) iapAndroidEnabled.value = androidEnabled;

    if (PaymentConfig.enableInAppPurchases &&
        Get.isRegistered<InAppPurchaseService>()) {
      unawaited(Get.find<InAppPurchaseService>().ensureStoreInitialized());
    }
  }

  // ===== APP VERSION =====
  void _loadAppVersion() {
    appVersion.value = AppInfo.fullVersion;
  }

  // ===== THEME METHODS =====
  void toggleTheme() {
    isDarkMode.value = !isDarkMode.value;
    _storage.setThemeName(
      isDarkMode.value
          ? EThemePreference.dark.name
          : EThemePreference.light.name,
    );
    Get.changeThemeMode(themeMode);
    update();
  }

  void setDarkMode(bool isDark) {
    isDarkMode.value = isDark;
    _storage.setThemeName(
      isDark ? EThemePreference.dark.name : EThemePreference.light.name,
    );
    Get.changeThemeMode(themeMode);
  }

  // ===== LOCALE METHODS =====
  void setLocale(String code) {
    localeCode.value = code;
    _storage.setLocaleCode(code);
    Get.updateLocale(locale);
    update();
  }

  void changeLocale(String code) => setLocale(code);

  void cycleLocale() {
    final keys = AppTranslations.supportedLocales.keys.toList();
    final currentIndex = keys.indexOf(localeCode.value);
    final nextIndex = (currentIndex + 1) % keys.length;
    setLocale(keys[nextIndex]);
  }

  // ===== CONVENIENCE =====
  bool isLocale(String code) => localeCode.value == code;

  // ===== RESET =====
  void resetToDefaults() {
    isDarkMode.value = Get.isDarkMode;
    _storage.setThemeName(
      isDarkMode.value
          ? EThemePreference.dark.name
          : EThemePreference.light.name,
    );
    Get.changeThemeMode(themeMode);
    setLocale('en_US');
  }
}
