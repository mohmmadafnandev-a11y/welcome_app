import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/features/generation/domain/thumbnail_style.dart';

/// Ids in the exact order of the supplied 24-style reference document.
const expectedIds = <String>[
  'documentary',
  'cinematic',
  'photorealistic',
  'render_3d',
  'cartoon_3d',
  'cartoon_2d',
  'anime',
  'comic_book',
  'minimalist',
  'editorial',
  'luxury',
  'vintage',
  'retro_pop',
  'neon_noir',
  'fantasy',
  'sci_fi',
  'dark_moody',
  'bright_playful',
  'sports_action',
  'gaming',
  'food_photography',
  'travel_adventure',
  'infographic',
  'surreal',
];

void main() {
  test('all 24 reference styles are present, in document order', () {
    expect(thumbnailStyles, hasLength(24));
    expect(thumbnailStyles.map((style) => style.id), expectedIds);
  });

  test('style ids and names are unique and descriptive', () {
    expect(thumbnailStyles.map((style) => style.id).toSet(), hasLength(24));
    expect(thumbnailStyles.map((style) => style.name).toSet(), hasLength(24));
    for (final style in thumbnailStyles) {
      expect(style.id, isNotEmpty);
      expect(style.name, isNotEmpty);
      expect(style.description.length, greaterThan(40));
      expect(style.keywords, isNotEmpty);
    }
  });

  test('categories match the reference grouping', () {
    Map<StyleCategory, List<String>> byCategory() {
      final result = <StyleCategory, List<String>>{};
      for (final style in thumbnailStyles) {
        result.putIfAbsent(style.category, () => []).add(style.id);
      }
      return result;
    }

    expect(byCategory(), {
      StyleCategory.realistic: [
        'documentary',
        'cinematic',
        'photorealistic',
        'editorial',
        'food_photography',
        'travel_adventure',
      ],
      StyleCategory.illustrated: [
        'render_3d',
        'cartoon_3d',
        'cartoon_2d',
        'anime',
        'comic_book',
        'infographic',
      ],
      StyleCategory.artDirection: [
        'minimalist',
        'luxury',
        'vintage',
        'retro_pop',
        'neon_noir',
        'dark_moody',
        'bright_playful',
      ],
      StyleCategory.genre: [
        'fantasy',
        'sci_fi',
        'sports_action',
        'gaming',
        'surreal',
      ],
    });
  });

  test('search matches names, descriptions and keywords', () {
    expect(searchThumbnailStyles('neon').map((style) => style.id), [
      'neon_noir',
    ]);
    expect(searchThumbnailStyles('halftone').map((style) => style.id), [
      'comic_book',
    ]);
    expect(searchThumbnailStyles('  GAming  ').map((style) => style.id), [
      'gaming',
    ]);
    expect(searchThumbnailStyles(''), hasLength(24));
    expect(searchThumbnailStyles('nothing matches this'), isEmpty);
  });

  test('category filter narrows the library', () {
    final genre = searchThumbnailStyles('', category: StyleCategory.genre);
    expect(genre.map((style) => style.id), [
      'fantasy',
      'sci_fi',
      'sports_action',
      'gaming',
      'surreal',
    ]);
    expect(
      searchThumbnailStyles(
        'food',
        category: StyleCategory.realistic,
      ).single.id,
      'food_photography',
    );
    expect(
      searchThumbnailStyles('food', category: StyleCategory.genre),
      isEmpty,
    );
  });

  test('unknown ids resolve to null', () {
    expect(thumbnailStyleById('gaming'), isNotNull);
    expect(thumbnailStyleById('minimal'), isNull);
    expect(thumbnailStyleById(''), isNull);
  });

  test('preview assets for styles exist and are only supplied samples', () {
    final withPreviews = thumbnailStyles
        .where((style) => style.previewAsset != null)
        .toList();
    expect(withPreviews, isNotEmpty);
    for (final style in withPreviews) {
      final file = File(style.previewAsset!);
      expect(file.existsSync(), isTrue, reason: style.previewAsset);
      expect(
        style.previewAsset,
        startsWith('assets/samples/showcase/'),
        reason: 'Style previews must come from the user-supplied showcase set.',
      );
    }
  });
}
