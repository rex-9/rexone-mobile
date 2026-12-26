// lib/modules/feedback/controllers/feedback.controller.dart
import 'dart:io' show Platform;
import 'dart:ui' show PlatformDispatcher;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/design/design.dart';
import 'package:rexone_mobile/helpers/helpers.dart';
import '../models/feedback.model.dart';
import '../services/feedback.service.dart';

class FeedbackController extends GetxController {
  late final FeedbackService _service;

  final textController = TextEditingController();
  final rating = 8.obs; // 1 to 10 scale
  final isSubmitting = false.obs;

  @override
  void onInit() {
    super.onInit();
    if (Get.isRegistered<FeedbackService>()) {
      _service = Get.find<FeedbackService>();
    } else {
      _service = Get.put(FeedbackService());
    }
  }

  @override
  void onClose() {
    textController.dispose();
    super.onClose();
  }

  void setRating(int value) {
    if (value >= 1 && value <= 10) {
      rating.value = value;
    }
  }

  Future<bool> submitFeedback() async {
    final content = textController.text.trim();
    if (content.isEmpty) {
      AppSnackbar.warning('Please enter your feedback');
      return false;
    }
    if (!requireOnline()) return false;

    try {
      isSubmitting.value = true;

      final appVersion = AppInfo.fullVersion;
      final currentRoute = Get.currentRoute.isNotEmpty ? Get.currentRoute : '/';
      final localeTag =
          Get.locale?.toLanguageTag() ??
          PlatformDispatcher.instance.locale.toLanguageTag();

      String os = 'unknown';
      if (!kIsWeb) {
        if (Platform.isAndroid) os = 'Android';
        if (Platform.isIOS) os = 'iOS';
      }

      final payload = <String, dynamic>{
        FeedbackKeys.content: content,
        FeedbackKeys.rating: rating.value,
        FeedbackKeys.page: currentRoute,
        FeedbackKeys.os: os,
        FeedbackKeys.appVersion: appVersion,
        FeedbackKeys.metadata: FeedbackMetadata(locale: localeTag).toJson(),
      };

      final response = await _service.submitFeedback(payload);

      if (response.success) {
        textController.clear();
        rating.value = 8;
        if (Get.isBottomSheetOpen == true || Get.isDialogOpen == true) {
          Get.back(); // Close bottom sheet/dialog smoothly
        }
        AppSnackbar.success(
          response.message.isNotEmpty
              ? response.message
              : 'Thank you for your feedback!',
        );
        return true;
      } else {
        AppSnackbar.error(
          response.isNetworkError
              ? response.message
              : (response.message.isNotEmpty
                    ? response.message
                    : AppLocales.common.error.tr),
        );
        return false;
      }
    } catch (e) {
      AppSnackbar.error(
        friendlyNetworkError(e, fallback: AppLocales.common.error.tr),
      );
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }
}
