import 'package:flutter/foundation.dart';

import 'project_input.dart';
import 'reference_file.dart';

const int maxReferenceBytes = 25 * 1024 * 1024;

const Set<String> allowedReferenceMimeTypes = {
  'image/jpeg',
  'image/png',
  'image/webp',
  'image/heic',
  'image/heif',
};

const Map<String, String> _extensionMimeTypes = {
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'jpe': 'image/jpeg',
  'png': 'image/png',
  'webp': 'image/webp',
  'heic': 'image/heic',
  'heif': 'image/heif',
};

/// Returns the canonical MIME type for a picked file.
///
/// Android pickers occasionally report `application/octet-stream` or a null
/// MIME type, so a valid extension is treated as authoritative in that case.
String canonicalReferenceMimeType({
  required String? mimeType,
  required String name,
}) {
  final normalized = (mimeType ?? '').trim().toLowerCase();
  if (normalized == 'image/jpg' || normalized == 'image/pjpeg') {
    return 'image/jpeg';
  }
  if (allowedReferenceMimeTypes.contains(normalized)) return normalized;

  final extension = name.contains('.')
      ? name.split('.').last.toLowerCase()
      : '';
  return _extensionMimeTypes[extension] ?? '';
}

/// Storage extension for an allowed image, without a leading dot.
String referenceExtension({required String mimeType, required String name}) {
  switch (canonicalReferenceMimeType(mimeType: mimeType, name: name)) {
    case 'image/png':
      return 'png';
    case 'image/webp':
      return 'webp';
    case 'image/heic':
      return 'heic';
    case 'image/heif':
      return 'heif';
    default:
      return 'jpg';
  }
}

/// Validation message for a picked reference, or null when acceptable.
String? validateReferenceFile(ReferenceFile file) {
  if (file.sizeBytes <= 0) {
    return '${file.safeName} is empty and cannot be uploaded.';
  }
  if (file.sizeBytes > maxReferenceBytes) {
    return '${file.safeName} is larger than 25 MB.';
  }
  final mime = canonicalReferenceMimeType(
    mimeType: file.mimeType,
    name: file.name,
  );
  if (!allowedReferenceMimeTypes.contains(mime)) {
    return '${file.safeName} is not a supported image. Use JPG, PNG, WebP or HEIC.';
  }
  return null;
}

/// Validated content rules for create and edit.
@immutable
class ProjectValidation {
  const ProjectValidation({this.contentError, this.quantityError});

  final String? contentError;
  final String? quantityError;

  bool get isValid => contentError == null && quantityError == null;
}

ProjectValidation validateProjectInput(
  ProjectInput input, {
  required int referenceCount,
}) {
  final hasText =
      input.videoTitle.trim().isNotEmpty ||
      input.videoDescription.trim().isNotEmpty ||
      input.thumbnailDescription.trim().isNotEmpty;
  final hasKeywords = normalizeKeywords(input.keywords).isNotEmpty;
  final contentError = hasText || hasKeywords || referenceCount > 0
      ? null
      : 'Add a title, reference image, keyword or description before creating.';
  final quantityError = input.imageQuantity < 1 || input.imageQuantity > 5
      ? 'Choose between one and five images.'
      : null;

  return ProjectValidation(
    contentError: contentError,
    quantityError: quantityError,
  );
}

/// Detects common raster signatures before upload, so a renamed non-image is
/// rejected even if the picker reports a plausible MIME type.
bool appearsToBeImageBytes(Uint8List bytes) {
  if (bytes.length < 12) return false;
  final isJpeg = bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF;
  final isPng =
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47;
  final isWebp =
      bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50;
  final isHeif =
      bytes[4] == 0x66 &&
      bytes[5] == 0x74 &&
      bytes[6] == 0x79 &&
      bytes[7] == 0x70;
  return isJpeg || isPng || isWebp || isHeif;
}
