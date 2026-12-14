import 'package:flutter/material.dart';

/// The 24 visual directions defined in
/// `StillCraft_24_Thumbnail_Styles_Reference.pdf`, in document order.
///
/// Descriptions are the document's wording. They are shared by the picker and
/// the AI planner; the backend carries the same instructions server-side.
enum StyleCategory {
  realistic('Realistic'),
  illustrated('Illustrated'),
  artDirection('Art direction'),
  genre('Genre');

  const StyleCategory(this.label);

  final String label;
}

@immutable
class ThumbnailStyle {
  const ThumbnailStyle({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.icon,
    required this.keywords,
    this.previewAsset,
  });

  final String id;
  final String name;
  final String description;
  final StyleCategory category;
  final IconData icon;
  final List<String> keywords;
  final String? previewAsset;

  bool matches(String query) {
    final term = query.trim().toLowerCase();
    if (term.isEmpty) return true;
    return name.toLowerCase().contains(term) ||
        description.toLowerCase().contains(term) ||
        keywords.any((keyword) => keyword.contains(term));
  }
}

const List<ThumbnailStyle> thumbnailStyles = [
  ThumbnailStyle(
    id: 'documentary',
    name: 'Documentary',
    description:
        'Authentic, cinematic documentary photography; natural lighting, '
        'realistic environments, restrained color grading, and an editorial '
        'sense of truth.',
    category: StyleCategory.realistic,
    icon: Icons.photo_camera_outlined,
    keywords: ['authentic', 'natural light', 'editorial', 'realism'],
  ),
  ThumbnailStyle(
    id: 'cinematic',
    name: 'Cinematic',
    description:
        'Film-poster composition with dramatic but believable lighting, '
        'strong subject separation, atmospheric depth, and a polished movie '
        'still aesthetic.',
    category: StyleCategory.realistic,
    icon: Icons.movie_outlined,
    keywords: ['film poster', 'dramatic', 'depth', 'movie still'],
    previewAsset: 'assets/samples/showcase/finance.jpg',
  ),
  ThumbnailStyle(
    id: 'photorealistic',
    name: 'Photorealistic',
    description:
        'Highly realistic photography, natural textures, accurate '
        'proportions, convincing materials, and lifelike lighting.',
    category: StyleCategory.realistic,
    icon: Icons.camera_alt_outlined,
    keywords: ['photo', 'lifelike', 'texture', 'accurate'],
    previewAsset: 'assets/samples/showcase/tech-review.jpg',
  ),
  ThumbnailStyle(
    id: 'render_3d',
    name: '3D Render',
    description:
        'High-quality 3D-rendered subjects and environments with refined '
        'materials, realistic shadows, dimensional depth, and clean '
        'composition.',
    category: StyleCategory.illustrated,
    icon: Icons.view_in_ar_outlined,
    keywords: ['3d', 'render', 'materials', 'clean'],
  ),
  ThumbnailStyle(
    id: 'cartoon_3d',
    name: '3D Cartoon',
    description:
        'Expressive stylized 3D characters, appealing shapes, soft detailed '
        'materials, vibrant but controlled colors, and family-friendly '
        'polish.',
    category: StyleCategory.illustrated,
    icon: Icons.face_retouching_natural,
    keywords: ['3d cartoon', 'stylized', 'family friendly'],
  ),
  ThumbnailStyle(
    id: 'cartoon_2d',
    name: '2D Cartoon',
    description:
        'Clean 2D illustrated characters, readable silhouettes, expressive '
        'poses, confident outlines, and a cohesive illustrated palette.',
    category: StyleCategory.illustrated,
    icon: Icons.brush_outlined,
    keywords: ['2d', 'illustration', 'outlines', 'silhouette'],
  ),
  ThumbnailStyle(
    id: 'anime',
    name: 'Anime',
    description:
        'Anime-inspired illustration with expressive faces, deliberate '
        'linework, stylized lighting, dynamic framing, and carefully '
        'controlled detail.',
    category: StyleCategory.illustrated,
    icon: Icons.animation_outlined,
    keywords: ['anime', 'linework', 'dynamic', 'expressive'],
  ),
  ThumbnailStyle(
    id: 'comic_book',
    name: 'Comic Book',
    description:
        'Bold graphic-novel artwork, strong ink contours, energetic poses, '
        'dramatic shadows, and selective halftone or print texture.',
    category: StyleCategory.illustrated,
    icon: Icons.auto_stories_outlined,
    keywords: ['comic', 'ink', 'halftone', 'graphic novel'],
  ),
  ThumbnailStyle(
    id: 'minimalist',
    name: 'Minimalist',
    description:
        'Very few visual elements, generous negative space, simple geometry, '
        'restrained colors, and one unmistakable focal subject.',
    category: StyleCategory.artDirection,
    icon: Icons.crop_square,
    keywords: ['minimal', 'negative space', 'geometry', 'simple'],
  ),
  ThumbnailStyle(
    id: 'editorial',
    name: 'Editorial',
    description:
        'Sophisticated magazine-style art direction, balanced typography '
        'space, intentional cropping, refined color palette, and clear visual '
        'hierarchy.',
    category: StyleCategory.realistic,
    icon: Icons.article_outlined,
    keywords: ['magazine', 'cropping', 'palette', 'hierarchy'],
  ),
  ThumbnailStyle(
    id: 'luxury',
    name: 'Luxury',
    description:
        'Premium restrained art direction, elegant lighting, rich material '
        'detail, precise composition, and a sophisticated limited palette.',
    category: StyleCategory.artDirection,
    icon: Icons.diamond_outlined,
    keywords: ['premium', 'elegant', 'materials', 'limited palette'],
  ),
  ThumbnailStyle(
    id: 'vintage',
    name: 'Vintage',
    description:
        'Period-inspired visual treatment with aged color character, subtle '
        'grain, era-appropriate styling, and an intentionally nostalgic mood.',
    category: StyleCategory.artDirection,
    icon: Icons.history_outlined,
    keywords: ['aged', 'grain', 'nostalgic', 'period'],
  ),
  ThumbnailStyle(
    id: 'retro_pop',
    name: 'Retro Pop',
    description:
        'Bold retro-inspired colors, graphic shapes, playful contrast, and '
        'energetic composition with a clean contemporary finish.',
    category: StyleCategory.artDirection,
    icon: Icons.palette_outlined,
    keywords: ['retro', 'graphic', 'bold color', 'playful'],
  ),
  ThumbnailStyle(
    id: 'neon_noir',
    name: 'Neon Noir',
    description:
        'Night-time atmosphere, selective neon illumination, deep shadows, '
        'reflective surfaces, and a controlled high-contrast palette.',
    category: StyleCategory.artDirection,
    icon: Icons.nightlight_outlined,
    keywords: ['neon', 'night', 'noir', 'reflective'],
  ),
  ThumbnailStyle(
    id: 'fantasy',
    name: 'Fantasy',
    description:
        'Imaginative worlds, magical atmosphere, rich environmental detail, '
        'dramatic scale, and coherent fantasy art direction.',
    category: StyleCategory.genre,
    icon: Icons.castle_outlined,
    keywords: ['magical', 'world', 'epic scale', 'imaginative'],
  ),
  ThumbnailStyle(
    id: 'sci_fi',
    name: 'Sci-Fi',
    description:
        'Futuristic environments and technology, clean speculative design, '
        'atmospheric lighting, and believable world-building details.',
    category: StyleCategory.genre,
    icon: Icons.rocket_launch_outlined,
    keywords: ['futuristic', 'technology', 'speculative', 'atmospheric'],
  ),
  ThumbnailStyle(
    id: 'dark_moody',
    name: 'Dark & Moody',
    description:
        'Low-key lighting, deep tonal range, atmospheric shadows, restrained '
        'highlights, and a serious dramatic mood.',
    category: StyleCategory.artDirection,
    icon: Icons.dark_mode_outlined,
    keywords: ['low-key', 'shadows', 'serious', 'dramatic'],
    previewAsset: 'assets/samples/showcase/mystery.jpg',
  ),
  ThumbnailStyle(
    id: 'bright_playful',
    name: 'Bright & Playful',
    description:
        'Optimistic high-key lighting, cheerful controlled colors, friendly '
        'visual energy, and an immediately readable subject.',
    category: StyleCategory.artDirection,
    icon: Icons.light_mode_outlined,
    keywords: ['high-key', 'cheerful', 'friendly', 'readable'],
    previewAsset: 'assets/samples/showcase/growth.jpg',
  ),
  ThumbnailStyle(
    id: 'sports_action',
    name: 'Sports Action',
    description:
        'Dynamic athletic moment, strong motion impression, crisp subject '
        'emphasis, energetic framing, and stadium or venue atmosphere.',
    category: StyleCategory.genre,
    icon: Icons.sports_soccer_outlined,
    keywords: ['athletic', 'motion', 'energetic', 'stadium'],
  ),
  ThumbnailStyle(
    id: 'gaming',
    name: 'Gaming',
    description:
        'High-impact gaming-inspired composition, dramatic character or '
        'environment focus, rich game-world detail, and clear visual '
        'hierarchy.',
    category: StyleCategory.genre,
    icon: Icons.sports_esports_outlined,
    keywords: ['game', 'character', 'impact', 'world detail'],
    previewAsset: 'assets/samples/showcase/gaming-reaction.jpg',
  ),
  ThumbnailStyle(
    id: 'food_photography',
    name: 'Food Photography',
    description:
        'Appetizing realistic food styling, carefully shaped light, tactile '
        'textures, fresh color, and close-up composition.',
    category: StyleCategory.realistic,
    icon: Icons.restaurant_outlined,
    keywords: ['food', 'appetizing', 'texture', 'close-up'],
  ),
  ThumbnailStyle(
    id: 'travel_adventure',
    name: 'Travel & Adventure',
    description:
        'Expansive sense of place, compelling landscapes, environmental '
        'scale, natural light, and an adventurous editorial mood.',
    category: StyleCategory.realistic,
    icon: Icons.landscape_outlined,
    keywords: ['landscape', 'scale', 'natural light', 'adventure'],
  ),
  ThumbnailStyle(
    id: 'infographic',
    name: 'Infographic',
    description:
        'Structured visual explanation using simple diagrams, clear grouping, '
        'restrained iconography, and space for readable labels.',
    category: StyleCategory.illustrated,
    icon: Icons.bar_chart_outlined,
    keywords: ['diagram', 'explanation', 'labels', 'structured'],
  ),
  ThumbnailStyle(
    id: 'surreal',
    name: 'Surreal',
    description:
        'Unexpected but visually coherent combinations, imaginative scale or '
        'perspective, dreamlike atmosphere, and deliberate art direction.',
    category: StyleCategory.genre,
    icon: Icons.blur_on_outlined,
    keywords: ['dreamlike', 'unexpected', 'perspective', 'coherent'],
  ),
];

ThumbnailStyle? thumbnailStyleById(String id) {
  for (final style in thumbnailStyles) {
    if (style.id == id) return style;
  }
  return null;
}

List<ThumbnailStyle> searchThumbnailStyles(
  String query, {
  StyleCategory? category,
}) {
  return thumbnailStyles
      .where(
        (style) =>
            (category == null || style.category == category) &&
            style.matches(query),
      )
      .toList(growable: false);
}
