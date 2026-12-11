import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';

import '../../projects/data/project_repository.dart';

enum ExportFailureCode {
  permissionDenied,
  notEnoughSpace,
  unsupportedFormat,
  network,
  notConfigured,
  unknown,
}

class ExportFailure implements Exception {
  const ExportFailure(this.code, this.message);

  final ExportFailureCode code;
  final String message;
}

String exportErrorMessage(Object error) {
  if (error is ExportFailure) return error.message;
  return 'The image could not be exported. Please try again.';
}

/// Loads private image bytes and hands them to the Android share sheet or the
/// device gallery. Kept behind an interface so tests never touch platform
/// channels.
abstract class ImageExportService {
  Future<Uint8List> loadStorageImage(String storagePath);

  Future<Uint8List> loadUrl(String url);

  Future<void> saveToGallery({
    required Uint8List bytes,
    required String fileName,
  });

  Future<void> shareImage({
    required Uint8List bytes,
    required String fileName,
    Rect? sharePositionOrigin,
  });
}

class DeviceImageExportService implements ImageExportService {
  DeviceImageExportService({required this.repository, http.Client? httpClient})
    : _httpClient = httpClient ?? http.Client();

  static const int maxBytes = 30 * 1024 * 1024;

  final ProjectRepository repository;
  final http.Client _httpClient;

  @override
  Future<Uint8List> loadStorageImage(String storagePath) async {
    try {
      final url = await repository.createSignedUrl(storagePath);
      return await loadUrl(url);
    } on ExportFailure {
      rethrow;
    } catch (error) {
      throw ExportFailure(ExportFailureCode.network, exportErrorMessage(error));
    }
  }

  @override
  Future<Uint8List> loadUrl(String url) async {
    try {
      final response = await _httpClient
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 45));
      if (response.statusCode != 200) {
        throw const ExportFailure(
          ExportFailureCode.network,
          'The image could not be downloaded. Check your connection and retry.',
        );
      }
      if (response.bodyBytes.length > maxBytes) {
        throw const ExportFailure(
          ExportFailureCode.unsupportedFormat,
          'The image is too large to export on this device.',
        );
      }
      if (response.bodyBytes.isEmpty) {
        throw const ExportFailure(
          ExportFailureCode.unknown,
          'The downloaded image was empty. Try again.',
        );
      }
      return response.bodyBytes;
    } on ExportFailure {
      rethrow;
    } catch (_) {
      throw const ExportFailure(
        ExportFailureCode.network,
        'The image could not be downloaded. Check your connection and retry.',
      );
    }
  }

  @override
  Future<void> saveToGallery({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final name = _baseName(fileName);
    try {
      await Gal.putImageBytes(bytes, album: 'StillCraft', name: name);
    } on GalException catch (error) {
      switch (error.type) {
        case GalExceptionType.permissionDenied:
          throw const ExportFailure(
            ExportFailureCode.permissionDenied,
            'Allow photo access to save this thumbnail.',
          );
        case GalExceptionType.notEnoughSpace:
          throw const ExportFailure(
            ExportFailureCode.notEnoughSpace,
            'There is not enough space to save this thumbnail.',
          );
        case GalExceptionType.notSupportedFormat:
          throw const ExportFailure(
            ExportFailureCode.unsupportedFormat,
            'This image format cannot be saved to the device gallery.',
          );
        case GalExceptionType.unexpected:
          throw const ExportFailure(
            ExportFailureCode.unknown,
            'The thumbnail could not be saved. Try again.',
          );
      }
    } catch (error) {
      throw ExportFailure(ExportFailureCode.unknown, exportErrorMessage(error));
    }
  }

  @override
  Future<void> shareImage({
    required Uint8List bytes,
    required String fileName,
    Rect? sharePositionOrigin,
  }) async {
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              bytes,
              name: fileName,
              mimeType: imageMimeFor(bytes, fileName),
            ),
          ],
          fileNameOverrides: [fileName],
          text: 'Made with StillCraft',
          subject: 'StillCraft thumbnail',
          sharePositionOrigin: sharePositionOrigin,
        ),
      );
    } catch (error) {
      throw ExportFailure(ExportFailureCode.unknown, exportErrorMessage(error));
    }
  }

  static String _baseName(String fileName) {
    final trimmed = fileName.trim();
    if (trimmed.isEmpty) return 'stillcraft-thumbnail';
    final dot = trimmed.lastIndexOf('.');
    return dot > 0 ? trimmed.substring(0, dot) : trimmed;
  }
}

String imageMimeFor(Uint8List bytes, String fileName) {
  if (bytes.length >= 8 && bytes[0] == 0x89 && bytes[1] == 0x50) {
    return 'image/png';
  }
  if (bytes.length >= 12 &&
      bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45) {
    return 'image/webp';
  }
  if (bytes.length >= 3 && bytes[0] == 0xff && bytes[1] == 0xd8) {
    return 'image/jpeg';
  }
  final lower = fileName.toLowerCase();
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.webp')) return 'image/webp';
  return 'image/jpeg';
}

String fileNameForImage({required String imageId, required String mimeType}) {
  final extension = switch (mimeType) {
    'image/png' => 'png',
    'image/webp' => 'webp',
    _ => 'jpg',
  };
  final safe = imageId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
  return 'stillcraft-${safe.isEmpty ? 'thumbnail' : safe}.$extension';
}
