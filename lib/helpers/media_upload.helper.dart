// lib/helpers/media_upload.helper.dart
import 'dart:io';

import 'package:rexone_mobile/helpers/file_size.helper.dart';

/// Allowed upload formats and pre-upload client validation for chat attachments.
class MediaUploadHelper {
  const MediaUploadHelper._();

  static const int defaultMaxImageSizeMb = 10;
  static const int defaultMaxDocSizeMb = 30;
  static const int defaultMaxAudioSizeMb = 100;
  static const int maxAttachmentsPerMessage = 4;

  static const List<String> imageExtensions = <String>[
    'jpg',
    'jpeg',
    'png',
    'webp',
    'gif',
    'heic',
    'heif',
    'bmp',
    'svg',
  ];

  static const List<String> documentExtensions = <String>[
    'pdf',
    'doc',
    'docx',
    'xls',
    'xlsx',
    'ppt',
    'pptx',
    'txt',
    'rtf',
    'md',
    'markdown',
    'csv',
    'tsv',
    'json',
  ];

  static const List<String> audioExtensions = <String>[
    'mp3',
    'wav',
    'm4a',
    'aac',
    'ogg',
    'flac',
    'amr',
    'caf',
  ];

  static const List<String> blockedExtensions = <String>[
    'mp4',
    'mov',
    'avi',
    'webm',
    'mkv',
    'zip',
  ];

  static String extensionOf(String pathOrName) {
    final dot = pathOrName.lastIndexOf('.');
    if (dot < 0 || dot == pathOrName.length - 1) return '';
    return pathOrName.substring(dot + 1).trim().toLowerCase();
  }

  /// Validates a picked attachment against allowed formats and size limits.
  /// Returns `null` when valid, or an error string when rejected.
  static String? validatePickedFile({
    required String path,
    required String name,
    int maxImageSizeMb = defaultMaxImageSizeMb,
    int maxDocSizeMb = defaultMaxDocSizeMb,
    int maxAudioSizeMb = defaultMaxAudioSizeMb,
  }) {
    final ext = extensionOf(name.trim().isNotEmpty ? name : path);
    if (blockedExtensions.contains(ext)) {
      return 'Videos and archives are not supported as chat attachments.';
    }

    final isImage = imageExtensions.contains(ext);
    final isDoc = documentExtensions.contains(ext);
    final isAudio = audioExtensions.contains(ext);
    if (ext.isEmpty || (!isImage && !isDoc && !isAudio)) {
      return 'Unsupported file format (.${ext.isEmpty ? 'unknown' : ext}).';
    }

    final maxMb = isImage
        ? maxImageSizeMb
        : isAudio
            ? maxAudioSizeMb
            : maxDocSizeMb;

    try {
      final file = File(path);
      if (file.existsSync()) {
        final sizeBytes = file.lengthSync();
        if (sizeBytes > maxMb * 1024 * 1024) {
          final sizeLabel = FileSizeHelper.formatBytes(sizeBytes);
          return '$name ($sizeLabel) exceeds the ${maxMb}MB limit.';
        }
      }
    } catch (_) {
      // Defer unreadable length handles to the upload layer.
    }

    return null;
  }
}
