// lib/design/components/app_media_source_sheet.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/design/design.dart';
import 'package:rexone_mobile/helpers/media_picker.helper.dart';

/// Bottom sheet allowing the user to pick an attachment source:
/// Camera, Photo Gallery, or Files.
class AppMediaSourceSheet extends StatelessWidget {
  const AppMediaSourceSheet({super.key});

  static Future<EMediaPickSource?> show(BuildContext context) {
    return Get.bottomSheet<EMediaPickSource>(
      const AppMediaSourceSheet(),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: EdgeInsets.fromLTRB(
        Design.spacing.lg,
        Design.spacing.md,
        Design.spacing.lg,
        Design.spacing.lg,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(Design.spacing.radiusLarge),
        ),
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(child: AppHandleBar()),
            SizedBox(height: Design.spacing.md),
            Text(AppLocales.ai.attachFile.tr, style: context.typo.headline3),
            SizedBox(height: Design.spacing.sm),
            AppListTile(
              leading: Icon(Icons.photo_camera_outlined, color: colors.primary),
              title: Text(AppLocales.ai.takePhoto.tr, style: context.typo.bodyLarge),
              onTap: () => Get.back(result: EMediaPickSource.camera),
            ),
            AppListTile(
              leading: Icon(Icons.photo_library_outlined, color: colors.primary),
              title: Text(AppLocales.ai.photoLibrary.tr, style: context.typo.bodyLarge),
              onTap: () => Get.back(result: EMediaPickSource.gallery),
            ),
            AppListTile(
              leading: Icon(Icons.attach_file_rounded, color: colors.primary),
              title: Text(AppLocales.ai.browseFiles.tr, style: context.typo.bodyLarge),
              subtitle: Text(
                AppLocales.ai.browseFilesHint.tr,
                style: context.typo.caption,
              ),
              onTap: () => Get.back(result: EMediaPickSource.files),
            ),
          ],
        ),
      ),
    );
  }
}
