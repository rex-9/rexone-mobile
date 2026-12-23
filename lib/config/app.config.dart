// lib/config/app.config.dart

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/helpers/helpers.dart';

class AppEnvironment {
  const AppEnvironment._();

  static const dev = '.env.dev';
  static const uat = '.env.uat';
  static const prod = '.env.prod';

  static const development = 'development';
  static const staging = 'staging';
  static const production = 'production';
}

class AppConfig {
  const AppConfig();

  // ===== CANONICAL BRAND CONSTANTS (2-Constant Brand SSOT) =====
  // Update ONLY these two defaults (or override APP_NAME / APP_SLUG in .env)
  // to control display branding and technical identifiers across Dart runtime.
  /// Default user-facing display brand name used across UI and translations.
  static const String defaultAppName = 'RexOne';

  /// Default technical brand slug used for storage seeds, offline DB names,
  /// media encryption salts, deep-link schemes, Live Activity channels,
  /// and native MethodChannel names.
  static const String defaultAppSlug = 'rexone';

  // ===== ENVIRONMENT VARIABLES =====
  /// Raw env key injected at build time via --dart-define (e.g. ".env.dev").
  static const String appEnv = String.fromEnvironment(
    AppConstants.envKey,
    defaultValue: AppEnvironment.dev,
  );

  /// Canonical environment name expected by the backend: development | staging | production.
  static String get environment => switch (appEnv) {
    AppEnvironment.dev => AppEnvironment.development,
    AppEnvironment.uat => AppEnvironment.staging,
    AppEnvironment.prod => AppEnvironment.production,
    _ => AppEnvironment.development,
  };
  static String _env(String key, [String fallback = '']) {
    try {
      if (dotenv.isInitialized) {
        return dotenv.env[key] ?? fallback;
      }
    } catch (_) {}
    return fallback;
  }

  /// Display brand name read from `APP_NAME`, falling back to [defaultAppName].
  static String get appName {
    final configured = _env(AppConstants.nameKey, defaultAppName).trim();
    return configured.isNotEmpty ? configured : defaultAppName;
  }

  static String get appVersion => AppInfo.version;

  /// Canonical technical brand slug read from `APP_SLUG`, falling back to
  /// [defaultAppSlug].
  /// Strictly decoupled from [appName] so user-facing brand updates never alter
  /// secure storage seeds, offline DB names, media encryption salts, native
  /// MethodChannels, or custom URL schemes.
  static String get appSlug {
    final configured = _env(AppConstants.slugKey, defaultAppSlug)
        .trim()
        .toLowerCase();
    final normalized = configured
        .replaceFirst(RegExp(r'\s+mobile$', caseSensitive: false), '')
        .replaceAll(RegExp(r'[^a-z0-9_]'), '_');
    return normalized.isNotEmpty ? normalized : defaultAppSlug;
  }

  /// Universal offline database name (`<appSlug>_offline`).
  static String get offlineDbName => '${appSlug}_offline';
  static String get apiBaseUrl => UrlHelper.normalizeBaseUrl(
    _env(AppConstants.apiBaseUrlKey, ''),
  );
  static String get wsBaseUrl {
    final api = apiBaseUrl;
    if (api.startsWith('${NetworkSchemes.https}://')) {
      return api.replaceFirst(
        '${NetworkSchemes.https}://',
        '${NetworkSchemes.wss}://',
      );
    } else if (api.startsWith('${NetworkSchemes.http}://')) {
      return api.replaceFirst(
        '${NetworkSchemes.http}://',
        '${NetworkSchemes.ws}://',
      );
    }
    return '${NetworkSchemes.ws}://$api';
  }

  static String get googleServerClientId =>
      _env(AppConstants.googleServerClientIdKey, '').trim();

  static String get oneSignalAppId =>
      _env(AppConstants.oneSignalAppIdKey, '');

  static String get androidAppId =>
      _env(AppConstants.androidAppIdKey, '');

  static String get iosAppId =>
      _env(AppConstants.iosAppIdKey, '');

  static String get offlineEncryptionKey =>
      _env(AppConstants.mediaOfflineEncryptionKey, '').trim();

  static String get fromEmail =>
      _env(AppConstants.fromEmailKey, '');
}
