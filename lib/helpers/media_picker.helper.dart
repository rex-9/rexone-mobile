// lib/helpers/media_picker.helper.dart
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:rexone_mobile/design/components/app_snackbar.dart';
import 'package:rexone_mobile/helpers/media_upload.helper.dart';
import 'package:rexone_mobile/services/permission.service.dart';

enum EMediaPickSource { camera, gallery, files }

class PickedMediaFile {
  const PickedMediaFile({
    required this.path,
    required this.name,
    required this.source,
  });

  final String path;
  final String name;
  final EMediaPickSource source;
}

class MediaPickerHelper {
  const MediaPickerHelper._();

  static Future<PickedMediaFile?> pick(EMediaPickSource source) =>
      switch (source) {
        EMediaPickSource.camera => pickFromCamera(),
        EMediaPickSource.gallery => pickFromGallery(),
        EMediaPickSource.files => pickFromFiles(),
      };

  static Future<PickedMediaFile?> pickFromCamera() async {
    try {
      if (Get.isRegistered<PermissionService>()) {
        final allowed = await Get.find<PermissionService>().ensureCamera();
        if (!allowed) return null;
      }
      final picked = await ImagePicker().pickImage(
        source: ImageSource.camera,
        imageQuality: 90,
      );
      if (picked == null) return null;
      return _validateResult(
        path: picked.path,
        name: picked.name,
        source: EMediaPickSource.camera,
      );
    } catch (error) {
      debugPrint('[MediaPickerHelper] pickFromCamera failed: $error');
      AppSnackbar.error('Unable to open camera.');
      return null;
    }
  }

  static Future<PickedMediaFile?> pickFromGallery() async {
    try {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (picked == null) return null;
      return _validateResult(
        path: picked.path,
        name: picked.name,
        source: EMediaPickSource.gallery,
      );
    } catch (error) {
      debugPrint('[MediaPickerHelper] pickFromGallery failed: $error');
      AppSnackbar.error('Unable to pick image.');
      return null;
    }
  }

  static Future<PickedMediaFile?> pickFromFiles() async {
    try {
      final file = await FilePickerPlatform.instance.pickFile(
        type: FileType.any,
      );
      if (file == null) return null;
      return _validateResult(
        path: file.path ?? '',
        name: file.name,
        source: EMediaPickSource.files,
      );
    } catch (error) {
      debugPrint('[MediaPickerHelper] pickFromFiles failed: $error');
      AppSnackbar.error('Unable to pick file.');
      return null;
    }
  }

  static PickedMediaFile? _validateResult({
    required String path,
    required String name,
    required EMediaPickSource source,
  }) {
    if (path.trim().isEmpty) {
      AppSnackbar.info('Selected file has no readable path.');
      return null;
    }
    final cleanName = name.trim().isNotEmpty
        ? name.trim()
        : path.split('/').last;
    final validationError = MediaUploadHelper.validatePickedFile(
      path: path,
      name: cleanName,
    );
    if (validationError != null) {
      AppSnackbar.error(validationError);
      return null;
    }
    return PickedMediaFile(path: path, name: cleanName, source: source);
  }
}
