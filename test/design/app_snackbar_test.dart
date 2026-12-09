import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:rexone_mobile/design/design.dart';

void main() {
  setUp(() {
    Get.testMode = true;
  });

  tearDown(() {
    AppSnackbar.dismiss();
    Get.reset();
  });

  testWidgets(
    'AppSnackbar supports rapid replacement and dismissal without AnimationController errors',
    (tester) async {
      await tester.pumpWidget(
        GetMaterialApp(
          home: Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () {
                  AppSnackbar.error('First error message');
                  AppSnackbar.error('Second error message');
                },
                child: const Text('Trigger'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Second error message'), findsOneWidget);
      expect(find.text('First error message'), findsNothing);

      await tester.drag(find.text('Second error message'), const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 300));

      expect(tester.takeException(), isNull);
    },
  );
}
