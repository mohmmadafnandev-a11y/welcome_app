import 'dart:async';

import 'package:image_picker/image_picker.dart';

import '../domain/reference_file.dart';

/// Picks reference images from the device without uploading anything.
abstract class ImagePickerService {
  Future<List<ReferenceFile>> pickImages();
}

class DeviceImagePickerService implements ImagePickerService {
  DeviceImagePickerService({ImagePicker? picker})
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<List<ReferenceFile>> pickImages() async {
    final files = <XFile>[];

    // The Android activity can be recreated while the picker is open. Recover
    // those results before opening the picker again.
    try {
      final lost = await _picker.retrieveLostData();
      if (!lost.isEmpty && lost.files != null) {
        files.addAll(lost.files!);
      }
    } catch (_) {
      // Lost-data recovery is best effort.
    }

    if (files.isEmpty) {
      final picked = await _picker.pickMultiImage(
        imageQuality: 95,
        maxWidth: 6000,
        maxHeight: 6000,
      );
      files.addAll(picked);
    }

    final references = <ReferenceFile>[];
    for (final file in files) {
      try {
        references.add(
          ReferenceFile(
            name: file.name,
            mimeType: file.mimeType ?? '',
            sizeBytes: await file.length(),
            path: file.path,
          ),
        );
      } catch (_) {
        // Skip files that cannot be read; the caller validates the rest.
      }
    }
    return references;
  }
}
