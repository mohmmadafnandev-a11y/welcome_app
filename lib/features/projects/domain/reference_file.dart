import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

/// A user-selected local image that has not been uploaded yet.
///
/// Bytes are read lazily so picking several large references does not allocate
/// all of them at once.
@immutable
class ReferenceFile {
  const ReferenceFile({
    required this.name,
    required this.mimeType,
    required this.sizeBytes,
    this.path,
    this.bytes,
  });

  /// In-memory variant used by tests and by recovered picker results.
  factory ReferenceFile.memory({
    required Uint8List bytes,
    required String name,
    String mimeType = 'image/png',
  }) {
    return ReferenceFile(
      name: name,
      mimeType: mimeType,
      sizeBytes: bytes.length,
      bytes: bytes,
    );
  }

  final String name;
  final String mimeType;
  final int sizeBytes;
  final String? path;
  final Uint8List? bytes;

  String get safeName {
    final trimmed = name.trim().replaceAll(RegExp(r'[\r\n\t]'), ' ');
    if (trimmed.isEmpty) return 'image';
    return trimmed.length > 255 ? trimmed.substring(0, 255) : trimmed;
  }

  ImageProvider get preview {
    if (bytes != null) return MemoryImage(bytes!);
    final filePath = path;
    if (filePath != null && filePath.isNotEmpty) {
      return FileImage(File(filePath));
    }
    throw StateError('Reference has neither bytes nor a path.');
  }

  Future<Uint8List> readBytes() async {
    if (bytes != null) return bytes!;
    final filePath = path;
    if (filePath == null || filePath.isEmpty) {
      throw StateError('Reference has neither bytes nor a path.');
    }
    return File(filePath).readAsBytes();
  }
}
