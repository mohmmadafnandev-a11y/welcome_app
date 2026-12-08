import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'glass_tokens.dart';

/// Global glass quality. Part 5 may reduce this on low-end devices.
final glassQualityProvider = Provider<GlassQuality>((ref) => GlassQuality.full);
