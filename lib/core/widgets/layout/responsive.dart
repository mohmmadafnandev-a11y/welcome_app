import 'package:flutter/widgets.dart';

import '../../layout/breakpoints.dart';

/// Layout helpers shared by every screen.
extension ScResponsiveContext on BuildContext {
  double get scWidth => MediaQuery.sizeOf(this).width;

  bool get scIsCompact => Breakpoints.isCompact(scWidth);

  bool get scIsTablet => Breakpoints.isExpanded(scWidth);

  /// Page gutters: 24 dp on phones, 48 dp on tablets.
  double get scHorizontalPadding => scIsTablet ? 48 : 24;

  /// Maximum readable content width on large screens.
  double get scMaxContentWidth => scIsTablet ? 920 : 760;
}
