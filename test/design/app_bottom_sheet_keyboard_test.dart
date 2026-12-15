import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:rexone_mobile/design/design.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.testMode = true;
  });

  tearDown(Get.reset);

  testWidgets(
    'AppBottomSheet inside Get.bottomSheet strips double viewInsets and stays within viewport above keyboard',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.view.resetViewInsets();
      });

      await tester.pumpWidget(
        GetMaterialApp(
          theme: Design.theme.dark,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () {
                    Get.bottomSheet<void>(
                      AppBottomSheet(
                        key: const Key('keyboard_sheet'),
                        avoidKeyboard: true,
                        maxHeightFraction: 0.9,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Text('Edit Sheet'),
                            SizedBox(height: 16),
                            TextField(key: Key('sheet_input')),
                          ],
                        ),
                      ),
                      backgroundColor: Colors.transparent,
                      isScrollControlled: true,
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pumpAndSettle();

      final sheetRect = tester.getRect(find.byKey(const Key('keyboard_sheet')));
      expect(sheetRect.top, greaterThanOrEqualTo(0));
      expect(sheetRect.bottom, lessThanOrEqualTo(844 - 320 + 0.5));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AppBottomSheet respects viewPadding.top below iOS Dynamic Island when Get.bottomSheet strips padding.top',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
      tester.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.view.resetPadding();
        tester.view.resetViewPadding();
        tester.view.resetViewInsets();
      });

      await tester.pumpWidget(
        GetMaterialApp(
          theme: Design.theme.dark,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () {
                    Get.bottomSheet<void>(
                      AppBottomSheet(
                        key: const Key('tall_keyboard_sheet'),
                        avoidKeyboard: true,
                        maxHeightFraction: 0.90,
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: const [
                              Text('Plans & Checkout'),
                              SizedBox(height: 520),
                              TextField(key: Key('coupon_input')),
                            ],
                          ),
                        ),
                      ),
                      backgroundColor: Colors.transparent,
                      isScrollControlled: true,
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      tester.view.viewInsets = const FakeViewPadding(bottom: 336);
      await tester.pumpAndSettle();

      final sheetRect = tester.getRect(find.byKey(const Key('tall_keyboard_sheet')));
      expect(sheetRect.top, greaterThanOrEqualTo(59 + 14));
      expect(sheetRect.bottom, lessThanOrEqualTo(844 - 336 + 0.5));
      expect(tester.takeException(), isNull);
    },
  );
}
