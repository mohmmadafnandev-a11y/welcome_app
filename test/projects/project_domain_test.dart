import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/features/projects/domain/project.dart';
import 'package:stillcraft/features/projects/domain/project_image.dart';
import 'package:stillcraft/features/projects/domain/project_input.dart';
import 'package:stillcraft/features/projects/domain/project_preferences.dart';
import 'package:stillcraft/features/projects/domain/project_validation.dart';
import 'package:stillcraft/features/projects/domain/reference_file.dart';

import '../support/fakes.dart';

Uint8List pngHeader({int length = 16}) {
  final bytes = Uint8List(length);
  bytes.setAll(0, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  return bytes;
}

void main() {
  group('Project model', () {
    test('parses a full database row', () {
      final project = Project.fromMap({
        'id': 'project-9',
        'firebase_uid': 'uid-9',
        'video_title': 'Studio tour',
        'video_description': 'A quick tour',
        'keywords': ['desk', 'studio'],
        'thumbnail_description': 'Warm rim light',
        'style': 'gaming',
        'aspect_ratio': '9:16',
        'image_quantity': 3,
        'status': 'draft',
        'cover_image_path': 'uid-9/cover.jpg',
        'archived_at': null,
        'created_at': '2026-12-01T10:00:00.000Z',
        'updated_at': '2026-12-02T10:00:00.000Z',
      });

      expect(project.id, 'project-9');
      expect(project.ownerUid, 'uid-9');
      expect(project.keywords, ['desk', 'studio']);
      expect(project.style, ProjectStyle.gaming);
      expect(project.aspectRatio, AspectRatioChoice.portrait);
      expect(project.quantityLabel, '3X');
      expect(project.isArchived, isFalse);
      expect(project.isDraft, isTrue);
      expect(project.coverImagePath, 'uid-9/cover.jpg');
      expect(project.createdAt.isUtc, isFalse);
    });

    test('falls back safely for missing or unknown values', () {
      final project = Project.fromMap({'id': 'bare'});

      expect(project.displayTitle, 'Untitled thumbnail');
      expect(project.keywords, isEmpty);
      expect(project.style, ProjectStyle.cinematic);
      expect(project.aspectRatio, AspectRatioChoice.landscape);
      expect(project.imageQuantity, 1);
      expect(project.statusLabel, 'Draft');
      expect(project.hasPreview, isFalse);
    });

    test('clamps quantity and splits legacy comma keywords', () {
      final project = Project.fromMap({
        'id': 'legacy',
        'keywords': 'one, two ,, three',
        'image_quantity': 99,
      });

      expect(project.keywords, ['one', 'two', 'three']);
      expect(project.imageQuantity, 5);
    });

    test('ownership never accepts an empty or mismatched uid', () {
      final project = testProject(uid: 'owner-1');

      expect(ownsProject(project, 'owner-1'), isTrue);
      expect(ownsProject(project, 'owner-2'), isFalse);
      expect(ownsProject(project, null), isFalse);
      expect(ownsProject(project, ''), isFalse);
    });
  });

  group('ProjectImage model', () {
    test('parses generated and uploaded metadata', () {
      final generated = ProjectImage.fromMap({
        'id': 'image-1',
        'project_id': 'project-1',
        'firebase_uid': 'uid-1',
        'kind': 'generated',
        'category': null,
        'storage_path': 'uid-1/projects/project-1/generated/image-1.jpg',
        'mime_type': 'image/jpeg',
        'size_bytes': 1024,
        'width': 1280,
        'height': 720,
        'original_name': 'cover.jpg',
        'created_at': '2026-12-03T08:00:00.000Z',
        'project': {'video_title': 'Studio tour', 'archived_at': null},
      });

      expect(generated.isGenerated, isTrue);
      expect(generated.isReference, isFalse);
      expect(generated.typeLabel, 'Generated thumbnail');
      expect(generated.projectDisplayTitle, 'Studio tour');
      expect(generated.resolutionLabel, '1280 × 720');
      expect(generated.projectArchived, isFalse);

      final uploaded = ProjectImage.fromMap({
        'id': 'image-2',
        'kind': 'uploaded',
        'category': 'background',
        'storage_path': 'uid-1/reference.png',
      });

      expect(uploaded.isGenerated, isFalse);
      expect(uploaded.category, ReferenceCategory.background);
      expect(uploaded.resolutionLabel, 'Unknown size');
    });

    test('unknown kind is treated as uploaded, never generated', () {
      final image = ProjectImage.fromMap({'id': 'x', 'kind': 'mystery'});

      expect(image.isGenerated, isFalse);
      expect(image.isReference, isTrue);
    });
  });

  group('keywords', () {
    test('normalizes trimming, spacing and case-insensitive duplicates', () {
      expect(
        normalizeKeywords(['  desk   setup ', 'Desk Setup', '', 'lighting']),
        ['desk setup', 'lighting'],
      );
    });

    test('caps the number of keywords and their length', () {
      final many = List.generate(30, (index) => 'keyword $index');
      expect(normalizeKeywords(many).length, maxKeywords);

      final long = 'x' * 60;
      final result = normalizeKeywords([long]);
      expect(result.single.length, maxKeywordLength);
    });

    test('rejects empty duplicates, long values and overflow', () {
      final keywords = <String>['desk'];

      expect(addKeyword(keywords, '   '), isNull);
      expect(keywords, ['desk']);
      expect(addKeyword(keywords, 'DESK'), 'That keyword is already added.');
      expect(
        addKeyword(keywords, 'x' * 41),
        'Keywords must be $maxKeywordLength characters or fewer.',
      );

      final full = List.generate(maxKeywords, (index) => 'k$index');
      expect(
        addKeyword(full, 'extra'),
        'You can add up to $maxKeywords keywords.',
      );
    });
  });

  group('project validation', () {
    test('requires some content before creating', () {
      const empty = ProjectInput.empty();
      final missing = validateProjectInput(empty, referenceCount: 0);

      expect(missing.isValid, isFalse);
      expect(missing.contentError, contains('Add a title'));

      final withKeyword = validateProjectInput(
        empty.copyWith(keywords: ['studio']),
        referenceCount: 0,
      );
      expect(withKeyword.isValid, isTrue);

      final withReference = validateProjectInput(empty, referenceCount: 1);
      expect(withReference.isValid, isTrue);
    });

    test('rejects out-of-range image quantities', () {
      final tooMany = validateProjectInput(
        const ProjectInput.empty().copyWith(videoTitle: 'A', imageQuantity: 9),
        referenceCount: 0,
      );

      expect(tooMany.quantityError, 'Choose between one and five images.');
    });
  });

  group('reference validation', () {
    test('accepts supported MIME types and extensions', () {
      expect(
        canonicalReferenceMimeType(mimeType: 'image/jpg', name: 'a.bin'),
        'image/jpeg',
      );
      expect(
        canonicalReferenceMimeType(mimeType: null, name: 'photo.HEIC'),
        'image/heic',
      );
      expect(
        canonicalReferenceMimeType(
          mimeType: 'application/octet-stream',
          name: 'image.webp',
        ),
        'image/webp',
      );
      expect(
        canonicalReferenceMimeType(mimeType: 'image/gif', name: 'anim.gif'),
        '',
      );
    });

    test('rejects empty, oversized and unsupported files', () {
      final empty = ReferenceFile(
        name: 'empty.png',
        mimeType: 'image/png',
        sizeBytes: 0,
      );
      expect(validateReferenceFile(empty), contains('is empty'));

      final oversized = ReferenceFile(
        name: 'huge.jpg',
        mimeType: 'image/jpeg',
        sizeBytes: maxReferenceBytes + 1,
      );
      expect(validateReferenceFile(oversized), contains('larger than 25 MB'));

      final unsupported = ReferenceFile(
        name: 'file.txt',
        mimeType: 'text/plain',
        sizeBytes: 10,
      );
      expect(validateReferenceFile(unsupported), contains('not a supported'));
    });

    test('detects image signatures instead of trusting file names', () {
      expect(appearsToBeImageBytes(pngHeader()), isTrue);

      final jpeg = Uint8List(12)..setAll(0, [0xFF, 0xD8, 0xFF]);
      expect(appearsToBeImageBytes(jpeg), isTrue);

      final webp = Uint8List(12)
        ..setAll(0, [0x52, 0x49, 0x46, 0x46])
        ..setAll(8, [0x57, 0x45, 0x42, 0x50]);
      expect(appearsToBeImageBytes(webp), isTrue);

      expect(
        appearsToBeImageBytes(Uint8List.fromList('hello world!'.codeUnits)),
        isFalse,
      );
      expect(appearsToBeImageBytes(Uint8List(4)), isFalse);
    });

    test('storage extension follows the canonical type', () {
      expect(referenceExtension(mimeType: 'image/png', name: 'photo'), 'png');
      expect(
        referenceExtension(mimeType: 'image/jpeg', name: 'photo.webp'),
        'jpg',
      );
    });
  });

  group('style persistence', () {
    test('every reference style round-trips through the style column', () {
      expect(ProjectStyle.presets, hasLength(24));
      for (final style in ProjectStyle.presets) {
        expect(style.definition, isNotNull);
        expect(ProjectStyle.fromStorage(style.storageValue), style);
      }
      expect(
        ProjectStyle.fromStorage(ProjectStyle.aiRecommended.storageValue),
        ProjectStyle.aiRecommended,
      );
    });

    test('custom directions round-trip inside the same column', () {
      const input = ProjectInput(
        videoTitle: 'Custom look',
        videoDescription: '',
        keywords: [],
        thumbnailDescription: '',
        style: ProjectStyle.custom,
        customStyleText: '  soft pastel paper-cut  ',
        aspectRatio: AspectRatioChoice.landscape,
        imageQuantity: 1,
      );

      expect(input.toMap()['style'], 'custom:soft pastel paper-cut');

      final project = Project.fromMap({
        'id': 'custom-1',
        'style': 'custom:soft pastel paper-cut',
      });

      expect(project.style, ProjectStyle.custom);
      expect(project.customStyleText, 'soft pastel paper-cut');
      expect(project.styleLabel, 'soft pastel paper-cut');
      expect(project.styleStorageValue, 'custom:soft pastel paper-cut');
    });

    test('legacy ids map to the closest reference style', () {
      expect(ProjectStyle.fromStorage('minimal'), ProjectStyle.minimalist);
      expect(
        ProjectStyle.fromStorage('realistic'),
        ProjectStyle.photorealistic,
      );
      expect(ProjectStyle.fromStorage('cartoon'), ProjectStyle.cartoon2d);
      expect(ProjectStyle.fromStorage(' GAMING '), ProjectStyle.gaming);
    });

    test('long custom directions are truncated in labels only', () {
      final long = 'a' * 60;
      final project = Project.fromMap({
        'id': 'custom-2',
        'style': 'custom:$long',
      });

      expect(project.styleLabel.length, 29);
      expect(project.styleLabel, endsWith('…'));
      expect(project.styleStorageValue, 'custom:$long');
    });

    test('a bare custom value never loses the preset fallback', () {
      final project = Project.fromMap({'id': 'bare-custom', 'style': 'custom'});

      expect(project.style, ProjectStyle.custom);
      expect(project.customStyleText, isEmpty);
      expect(project.styleLabel, 'Custom');
      expect(project.styleStorageValue, 'custom');
    });
  });
}
