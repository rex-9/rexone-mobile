// test/design/day_night_ui_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/design/design.dart';
import 'package:rexone_mobile/locales/app_translations.dart';
import 'package:rexone_mobile/models/models.dart';
import 'package:rexone_mobile/modules/auth/auth.dart';
import 'package:rexone_mobile/modules/notification/notification.dart';
import 'package:rexone_mobile/services/analytics.service.dart';
import 'package:rexone_mobile/services/push_notification.service.dart';
import 'package:rexone_mobile/services/socket.service.dart';
import 'package:rexone_mobile/services/storage.service.dart';
import '../mocks/test_services.dart';

Widget _wrapWithTheme({required ThemeData theme, required Widget child}) {
  return GetMaterialApp(
    key: ValueKey(theme.brightness),
    translations: AppTranslations(),
    locale: const Locale('en', 'US'),
    theme: theme,
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.testMode = true;
  });

  tearDown(() {
    Get.reset();
  });

  group('Day & Night Theme Contrast Invariants', () {
    test('Dark theme snackbar does not paint white text on white background', () {
      final darkTheme = Design.theme.dark;
      expect(
        darkTheme.snackBarTheme.backgroundColor,
        equals(Design.colors.night.card),
      );
      expect(
        darkTheme.snackBarTheme.contentTextStyle?.color,
        equals(Design.colors.night.textPrimary),
      );
      expect(
        darkTheme.snackBarTheme.backgroundColor,
        isNot(equals(darkTheme.snackBarTheme.contentTextStyle?.color)),
      );
    });

    testWidgets(
      'AppButton renders high-contrast text and icon colors in Day Mode',
      (tester) async {
        await tester.pumpWidget(
          _wrapWithTheme(
            theme: Design.theme.light,
            child: Column(
              children: [
                AppButton(
                  type: EButtonType.primary,
                  text: 'Primary Action',
                  icon: Design.icons.openLink,
                  onPressed: () {},
                ),
                AppButton(
                  type: EButtonType.secondary,
                  text: 'Secondary Action',
                  icon: Design.icons.openLink,
                  onPressed: () {},
                ),
                AppButton(
                  type: EButtonType.neon,
                  text: 'Neon Action',
                  icon: Design.icons.openLink,
                  onPressed: () {},
                ),
              ],
            ),
          ),
        );

        final primaryText = tester.widget<Text>(find.text('Primary Action'));
        expect(primaryText.style?.color, isNull);
        final primaryDefault = DefaultTextStyle.of(
          tester.element(find.text('Primary Action')),
        );
        expect(primaryDefault.style.color, equals(Design.colors.onPrimary));
        final primaryIconTheme = IconTheme.of(
          tester.element(find.text('Primary Action')),
        );
        expect(primaryIconTheme.color, equals(Design.colors.onPrimary));

        final secondaryDefault = DefaultTextStyle.of(
          tester.element(find.text('Secondary Action')),
        );
        expect(secondaryDefault.style.color, equals(Design.colors.primary));
        final secondaryIconTheme = IconTheme.of(
          tester.element(find.text('Secondary Action')),
        );
        expect(secondaryIconTheme.color, equals(Design.colors.primary));

        final neonDefault = DefaultTextStyle.of(
          tester.element(find.text('Neon Action')),
        );
        expect(neonDefault.style.color, equals(Design.colors.day.textPrimary));
        expect(
          neonDefault.style.color,
          isNot(equals(Design.colors.day.glass.card)),
        );
      },
    );

    testWidgets(
      'AppButton renders high-contrast text and icon colors in Night Mode',
      (tester) async {
        await tester.pumpWidget(
          _wrapWithTheme(
            theme: Design.theme.dark,
            child: Column(
              children: [
                AppButton(
                  type: EButtonType.primary,
                  text: 'Primary Night',
                  icon: Design.icons.openLink,
                  onPressed: () {},
                ),
                AppButton(
                  type: EButtonType.neon,
                  text: 'Neon Night',
                  icon: Design.icons.openLink,
                  onPressed: () {},
                ),
              ],
            ),
          ),
        );

        final primaryDefault = DefaultTextStyle.of(
          tester.element(find.text('Primary Night')),
        );
        expect(primaryDefault.style.color, equals(Design.colors.onPrimary));

        final neonDefault = DefaultTextStyle.of(
          tester.element(find.text('Neon Night')),
        );
        expect(
          neonDefault.style.color,
          equals(Design.colors.night.textPrimary),
        );
      },
    );

    testWidgets(
      'AppBadge neon, AppTooltip, AppInputField, AppDropdown, AppRatingSlider render cleanly in Day and Night themes',
      (tester) async {
        for (final entry in {
          'day': Design.theme.light,
          'night': Design.theme.dark,
        }.entries) {
          final expectedTextColor = entry.key == 'day'
              ? Design.colors.day.textPrimary
              : Design.colors.night.textPrimary;

          await tester.pumpWidget(
            _wrapWithTheme(
              theme: entry.value,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const AppBadge(
                      text: 'Neon Tag',
                      type: EBadgeVariant.neon,
                    ),
                    const SizedBox(height: 12),
                    const AppInputField(
                      label: 'Release Notes',
                      tooltip: 'Explain what changed in this release.',
                      hint: 'Enter details',
                    ),
                    const SizedBox(height: 12),
                    AppDropdown<String>(
                      label: 'Category',
                      tooltip: 'Choose the feedback category.',
                      value: 'general',
                      options: const [
                        AppDropdownOption(value: 'general', label: 'General'),
                        AppDropdownOption(value: 'bug', label: 'Bug'),
                      ],
                      onChanged: (_) {},
                    ),
                    const SizedBox(height: 12),
                    AppRatingSlider(
                      value: 9,
                      label: 'Experience',
                      tooltip: 'Rate your experience from 1 to 10.',
                      onChanged: (_) {},
                    ),
                  ],
                ),
              ),
            ),
          );

          final badgeText = tester.widget<Text>(find.text('Neon Tag'));
          expect(badgeText.style?.color, equals(expectedTextColor));
          expect(find.byType(AppTooltip), findsNWidgets(3));
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'NotificationPage displays metadata ctaText and badge cleanly in Day and Night themes',
      (tester) async {
        for (final theme in [Design.theme.light, Design.theme.dark]) {
          Get.reset();
          Get.testMode = true;

          final fakeService = FakeNotificationService();
          fakeService.notificationsResponse =
              PaginatedResponse<NotificationModel>(
                records: [
                  NotificationModel(
                    id: 'notif_qa_1',
                    title: 'Welcome to RexOne QA',
                    message: 'Short notification with CTA label in metadata.',
                    link: '/ai',
                    read: false,
                    metadata: const NotificationMetadata(
                      ctaText: 'Open AI Profiles',
                      type: 'system',
                    ),
                    createdAt: DateTime.now(),
                  ),
                ],
                message: 'OK',
                statusCode: 200,
                success: true,
                pagination: const PaginationMeta(
                  currentPage: 1,
                  totalPages: 1,
                  totalCount: 1,
                  limit: 20,
                ),
              );
          fakeService.unreadCount = 1;

          Get.put<NotificationService>(fakeService);
          Get.put<AuthService>(FakeAuthService());
          Get.put<StorageService>(FakeStorageService());
          Get.put<AnalyticsService>(FakeAnalyticsService());
          Get.put<PushNotificationService>(FakePushNotificationService());
          Get.put<SocketService>(FakeSocketService());
          Get.put(AuthController());
          Get.put(NotificationController());

          await tester.pumpWidget(
            GetMaterialApp(
              key: ValueKey(theme.brightness),
              translations: AppTranslations(),
              locale: const Locale('en', 'US'),
              theme: theme,
              home: const NotificationPage(),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Welcome to RexOne QA'), findsOneWidget);
          expect(find.text('Open AI Profiles'), findsOneWidget);
          expect(find.text('System'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
