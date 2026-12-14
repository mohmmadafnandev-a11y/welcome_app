import '../../generation/domain/thumbnail_style.dart';

/// Fixed style identities stored as text in Supabase.
///
/// The 24 visual directions come from the supplied style reference. `custom`
/// stores its free text after a `custom:` prefix inside the same text column,
/// so no schema change is needed. `aiRecommended` lets the planner choose.
enum ProjectStyle {
  documentary('documentary', 'Documentary'),
  cinematic('cinematic', 'Cinematic'),
  photorealistic('photorealistic', 'Photorealistic'),
  render3d('render_3d', '3D Render'),
  cartoon3d('cartoon_3d', '3D Cartoon'),
  cartoon2d('cartoon_2d', '2D Cartoon'),
  anime('anime', 'Anime'),
  comicBook('comic_book', 'Comic Book'),
  minimalist('minimalist', 'Minimalist'),
  editorial('editorial', 'Editorial'),
  luxury('luxury', 'Luxury'),
  vintage('vintage', 'Vintage'),
  retroPop('retro_pop', 'Retro Pop'),
  neonNoir('neon_noir', 'Neon Noir'),
  fantasy('fantasy', 'Fantasy'),
  sciFi('sci_fi', 'Sci-Fi'),
  darkMoody('dark_moody', 'Dark & Moody'),
  brightPlayful('bright_playful', 'Bright & Playful'),
  sportsAction('sports_action', 'Sports Action'),
  gaming('gaming', 'Gaming'),
  foodPhotography('food_photography', 'Food Photography'),
  travelAdventure('travel_adventure', 'Travel & Adventure'),
  infographic('infographic', 'Infographic'),
  surreal('surreal', 'Surreal'),
  custom('custom', 'Custom'),
  aiRecommended('ai_recommended', 'AI Recommended');

  const ProjectStyle(this.storageValue, this.label);

  final String storageValue;
  final String label;

  static const String customPrefix = 'custom:';

  /// Styles that represent one of the document's 24 directions.
  static final List<ProjectStyle> presets = values
      .where((style) => style != custom && style != aiRecommended)
      .toList(growable: false);

  ThumbnailStyle? get definition => thumbnailStyleById(storageValue);

  bool get isPreset => presets.contains(this);

  static ProjectStyle fromStorage(Object? value) {
    final raw = value?.toString().trim() ?? '';
    final normalized = raw.startsWith(customPrefix)
        ? custom.storageValue
        : _legacyAliases[raw.toLowerCase()] ?? raw.toLowerCase();
    for (final style in values) {
      if (style.storageValue == normalized) return style;
    }
    return ProjectStyle.cinematic;
  }

  /// Free text stored after `custom:` in the project style column.
  static String customTextFromStorage(Object? value) {
    final raw = value?.toString().trim() ?? '';
    if (!raw.startsWith(customPrefix)) return '';
    return raw.substring(customPrefix.length).trim();
  }

  String storageValueWith(String customText) {
    if (this != ProjectStyle.custom) return storageValue;
    final text = customText.trim();
    return text.isEmpty ? storageValue : '$customPrefix$text';
  }

  /// Older projects used these ids before the 24-style library.
  static const Map<String, String> _legacyAliases = {
    'minimal': 'minimalist',
    'realistic': 'photorealistic',
    'cartoon': 'cartoon_2d',
  };
}

enum AspectRatioChoice {
  landscape('16:9', '16:9'),
  square('1:1', '1:1'),
  portrait('9:16', '9:16'),
  classic('4:3', '4:3'),
  tall('3:4', '3:4');

  const AspectRatioChoice(this.storageValue, this.label);

  final String storageValue;
  final String label;

  static AspectRatioChoice fromStorage(Object? value) {
    final normalized = value?.toString().trim() ?? '';
    for (final choice in values) {
      if (choice.storageValue == normalized) return choice;
    }
    return AspectRatioChoice.landscape;
  }
}

enum ProjectImageKind {
  generated('generated', 'Generated'),
  uploaded('uploaded', 'Uploaded');

  const ProjectImageKind(this.storageValue, this.label);

  final String storageValue;
  final String label;

  static ProjectImageKind fromStorage(Object? value) {
    return value?.toString() == generated.storageValue ? generated : uploaded;
  }
}

enum ReferenceCategory {
  character('character', 'Character / Face'),
  background('background', 'Background'),
  object('object', 'Object'),
  other('other', 'Other');

  const ReferenceCategory(this.storageValue, this.label);

  final String storageValue;
  final String label;

  static ReferenceCategory fromStorage(Object? value) {
    final normalized = value?.toString().trim().toLowerCase() ?? '';
    for (final category in values) {
      if (category.storageValue == normalized) return category;
    }
    return ReferenceCategory.other;
  }
}
