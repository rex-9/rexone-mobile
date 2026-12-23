import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rexone_mobile/config/app.config.dart';
import 'package:rexone_mobile/constants/app.constants.dart';
import 'package:rexone_mobile/constants/media_download.constants.dart';
import 'package:rexone_mobile/constants/notification.constants.dart';
import 'package:rexone_mobile/locales/app_locales.dart';
import 'package:rexone_mobile/locales/app_translations.dart';
import 'package:rexone_mobile/modules/media/audio/services/now_playing.bridge.dart';
import 'package:rexone_mobile/routes/app.routes.dart';
import 'package:rexone_mobile/services/media_download_notification.service.dart';

void main() {
  tearDown(() {
    dotenv.clean();
  });

  group('AppConfig 2-constant brand SSOT', () {
    test('exposes canonical defaults and keeps appSlug pinned to rexone', () {
      dotenv.clean();

      expect(AppConstants.slugKey, equals('APP_SLUG'));
      expect(AppConfig.defaultAppName, equals('RexOne'));
      expect(AppConfig.defaultAppSlug, equals('rexone'));
      expect(AppConfig.appName, equals('RexOne'));
      expect(AppConfig.appSlug, equals('rexone'));
      expect(AppConfig.offlineDbName, equals('rexone_offline'));
    });

    test(
      'resolves all storage keys, channels, IDs, and schemes identically from appSlug',
      () {
        dotenv.loadFromString(envString: 'APP_NAME=RexOne\n');

        expect(AppConfig.appName, equals('RexOne'));
        expect(AppConfig.appSlug, equals('rexone'));
        expect(AppConfig.offlineDbName, equals('rexone_offline'));
        expect(
          '${AppConfig.appSlug}_mobile_auth_secure_seed_2026',
          equals('rexone_mobile_auth_secure_seed_2026'),
        );
        expect(MediaDownloadConstants.plaintextRootDirName, equals('rexone'));
        expect(
          MediaDownloadConstants.keySalt,
          equals('rexone_mobile_offline_v1'),
        );
        expect(
          MediaDownloadConstants.liveActivityMethodChannel,
          equals('rexone/media_download_live_activity'),
        );
        expect(
          MediaDownloadNotificationService.liveActivityChannel.name,
          equals('rexone/media_download_live_activity'),
        );
        expect(NowPlayingBridge.channel.name, equals('rexone/now_playing'));
        expect(NotificationConstants.appUrlScheme, equals('rexone'));
        expect(
          NotificationConstants.iosLiveActivityUrlScheme,
          equals('rexone'),
        );
        expect(
          AppRoutes.resolveNotificationRoute('rexone://ai'),
          equals(AppRoutes.ai),
        );
      },
    );

    test(
      'propagates APP_NAME updates to translations while keeping technical channels and storage pinned',
      () {
        dotenv.loadFromString(envString: 'APP_NAME=RexOne\n');
        expect(
          AppTranslations.translate(
            AppLocales.common.welcomeHome,
            localeCode: 'en',
          ),
          equals('Welcome to RexOne!'),
        );

        dotenv.loadFromString(envString: 'APP_NAME=Orbit App\n');

        expect(AppConfig.appName, equals('Orbit App'));
        expect(AppConfig.appSlug, equals('rexone'));

        // Display brand strings update dynamically from APP_NAME (including cache invalidation)
        final translations = AppTranslations().keys;
        expect(
          translations['en_US']![AppLocales.common.welcomeHome],
          equals('Welcome to Orbit App!'),
        );
        expect(
          translations['my_MM']![AppLocales.common.welcomeHome],
          equals('Orbit App မှ ကြိုဆိုပါတယ်!'),
        );
        expect(
          translations['en_US']![AppLocales.auth.initial.title],
          equals('✨ Welcome to Orbit App ✨'),
        );
        expect(
          translations['my_MM']![AppLocales.auth.initial.title],
          equals('✨ Orbit App မှ ကြိုဆိုပါသည် ✨'),
        );
        expect(
          AppTranslations.translate(
            AppLocales.feedback.description,
            localeCode: 'en',
          ),
          equals('We value your thoughts and ideas to help improve Orbit App.'),
        );
        expect(
          AppTranslations.translate(
            AppLocales.feedback.description,
            localeCode: 'my',
          ),
          equals(
            'Orbit App ပိုမိုကောင်းမွန်စေရန် သင့်အကြံပြုချက်ကို ကြိုဆိုပါသည်။',
          ),
        );
        expect(
          AppTranslations.translate(
            AppLocales.notification.webOnlyTitle,
            localeCode: 'en',
          ),
          equals('Available on Orbit App Web'),
        );
        expect(
          AppTranslations.translate(
            AppLocales.notification.webOnlyMessage,
            localeCode: 'en',
          ),
          equals(
            'This change is managed in the Orbit App Web admin portal. View it there for full details.',
          ),
        );
        expect(
          AppTranslations.translate(
            AppLocales.notification.externalMessage,
            localeCode: 'en',
          ),
          equals('This link will leave Orbit App and open in your browser.'),
        );
        expect(
          AppTranslations.translate(
            AppLocales.notification.webOnlyTitle,
            localeCode: 'my',
          ),
          equals('Orbit App Web တွင် ရနိုင်သည်'),
        );
        expect(
          AppTranslations.translate(
            AppLocales.notification.webOnlyMessage,
            localeCode: 'my',
          ),
          equals(
            'ဤအပြောင်းအလဲကို Orbit App Web admin portal တွင် စီမံထားသည်။ အသေးစိတ်ကို ထိုနေရာတွင် ကြည့်ပါ။',
          ),
        );
        expect(
          AppTranslations.translate(
            AppLocales.notification.externalMessage,
            localeCode: 'my',
          ),
          equals('ဤလင့်ခ်သည် Orbit App မှထွက်ပြီး browser တွင် ဖွင့်ပါမည်။'),
        );

        // Technical identifiers stay pinned to appSlug
        expect(AppConfig.offlineDbName, equals('rexone_offline'));
        expect(
          '${AppConfig.appSlug}_mobile_auth_secure_seed_2026',
          equals('rexone_mobile_auth_secure_seed_2026'),
        );
        expect(MediaDownloadConstants.plaintextRootDirName, equals('rexone'));
        expect(
          MediaDownloadConstants.keySalt,
          equals('rexone_mobile_offline_v1'),
        );
        expect(
          MediaDownloadConstants.liveActivityMethodChannel,
          equals('rexone/media_download_live_activity'),
        );
        expect(
          MediaDownloadNotificationService.liveActivityChannel.name,
          equals('rexone/media_download_live_activity'),
        );
        expect(NowPlayingBridge.channel.name, equals('rexone/now_playing'));
        expect(NotificationConstants.appUrlScheme, equals('rexone'));
        expect(
          NotificationConstants.iosLiveActivityUrlScheme,
          equals('rexone'),
        );
        expect(
          AppRoutes.resolveNotificationRoute('rexone://ai'),
          equals(AppRoutes.ai),
        );
      },
    );

    test('falls back to defaults if APP_NAME or APP_SLUG is blank', () {
      dotenv.loadFromString(envString: 'APP_NAME=   \nAPP_SLUG=   \n');

      expect(AppConfig.appName, equals('RexOne'));
      expect(AppConfig.appSlug, equals('rexone'));
    });

    test(
      'honors explicit APP_SLUG override across all channels, storage keys, and schemes',
      () {
        dotenv.loadFromString(
          envString: 'APP_NAME=Orbit App\nAPP_SLUG=custom_slug\n',
        );

        expect(AppConfig.appName, equals('Orbit App'));
        expect(AppConfig.appSlug, equals('custom_slug'));
        expect(AppConfig.offlineDbName, equals('custom_slug_offline'));
        expect(
          '${AppConfig.appSlug}_mobile_auth_secure_seed_2026',
          equals('custom_slug_mobile_auth_secure_seed_2026'),
        );
        expect(
          MediaDownloadConstants.plaintextRootDirName,
          equals('custom_slug'),
        );
        expect(
          MediaDownloadConstants.keySalt,
          equals('custom_slug_mobile_offline_v1'),
        );
        expect(
          MediaDownloadConstants.liveActivityMethodChannel,
          equals('custom_slug/media_download_live_activity'),
        );
        expect(
          MediaDownloadNotificationService.liveActivityChannel.name,
          equals('custom_slug/media_download_live_activity'),
        );
        expect(
          NowPlayingBridge.channel.name,
          equals('custom_slug/now_playing'),
        );
        expect(NotificationConstants.appUrlScheme, equals('custom_slug'));
        expect(
          NotificationConstants.iosLiveActivityUrlScheme,
          equals('custom_slug'),
        );

        // RFC 3986 URI schemes disallow underscores; alphanumeric APP_SLUG routes deep links cleanly.
        dotenv.loadFromString(
          envString: 'APP_NAME=Orbit App\nAPP_SLUG=customapp\n',
        );
        expect(NotificationConstants.appUrlScheme, equals('customapp'));
        expect(
          AppRoutes.resolveNotificationRoute('customapp://ai'),
          equals(AppRoutes.ai),
        );
      },
    );
  });
}
