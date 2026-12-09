/// Fixed preference vocabularies stored as text in Supabase.
///
/// Values are stable storage identifiers. Labels are presentation-only and may
/// change without a migration.
enum ProjectStyle {
  documentary('documentary', 'Documentary'),
  cinematic('cinematic', 'Cinematic'),
  cartoon('cartoon', 'Cartoon'),
  realistic('realistic', 'Realistic'),
  minimal('minimal', 'Minimal'),
  gaming('gaming', 'Gaming'),
  custom('custom', 'Custom / AI recommended');

  const ProjectStyle(this.storageValue, this.label);

  final String storageValue;
  final String label;

  static ProjectStyle fromStorage(Object? value) {
    final normalized = value?.toString().trim().toLowerCase() ?? '';
    for (final style in values) {
      if (style.storageValue == normalized) return style;
    }
    return ProjectStyle.cinematic;
  }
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
