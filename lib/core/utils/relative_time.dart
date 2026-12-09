/// Human-friendly relative time used by project and image metadata.
///
/// Kept pure so tests can control [now]. Returns an empty string for null.
String relativeTime(DateTime? date, {DateTime? now}) {
  if (date == null) return '';
  final local = date.toLocal();
  final reference = (now ?? DateTime.now()).toLocal();
  final difference = reference.difference(local);

  if (difference.isNegative || difference.inMinutes < 1) return 'Just now';
  if (difference.inHours < 1) return '${difference.inMinutes}m ago';
  if (difference.inHours < 24) return '${difference.inHours}h ago';
  if (difference.inDays == 1) return 'Yesterday';
  if (difference.inDays < 7) return '${difference.inDays}d ago';
  return formatShortDate(local, now: reference);
}

const _monthsShort = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

const _monthsLong = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// `May 14` for the current year, `May 14, 2025` otherwise.
String formatShortDate(DateTime date, {DateTime? now}) {
  final local = date.toLocal();
  final reference = (now ?? DateTime.now()).toLocal();
  final month = _monthsShort[local.month - 1];
  if (local.year == reference.year) return '$month ${local.day}';
  return '$month ${local.day}, ${local.year}';
}

/// `December 9, 2026`.
String formatLongDate(DateTime date) {
  final local = date.toLocal();
  return '${_monthsLong[local.month - 1]} ${local.day}, ${local.year}';
}

/// `2.4 MB`, `840 KB`.
String formatFileSize(int? bytes) {
  if (bytes == null || bytes <= 0) return 'Unknown size';
  const kilobyte = 1024;
  const megabyte = kilobyte * 1024;
  if (bytes >= megabyte) {
    final value = bytes / megabyte;
    return '${value.toStringAsFixed(value >= 10 ? 0 : 1)} MB';
  }
  if (bytes >= kilobyte) return '${(bytes / kilobyte).round()} KB';
  return '$bytes B';
}

/// Capitalises the first letter of a storage/status value.
String sentenceCase(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return trimmed;
  return trimmed[0].toUpperCase() + trimmed.substring(1);
}
