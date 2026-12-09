import 'package:flutter/material.dart';

/// Shared adaptive grid math for project and gallery cards.
int gridColumnCount(double width) {
  if (width >= 1000) return 4;
  if (width >= 840) return 4;
  if (width >= 600) return 3;
  return 2;
}

const double gridSpacing = 12;

/// Extra vertical space for two title lines plus metadata, scaled with the
/// active text scale so 1.3x layouts never clip captions. The growth covers
/// both text lines (two title rows plus the metadata row).
double gridCaptionExtent(BuildContext context, {double base = 82}) {
  final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
  return base + ((scale - 1) * 52);
}

SliverGridDelegate projectGridDelegate(
  BuildContext context,
  double crossAxisExtent,
) {
  final columns = gridColumnCount(crossAxisExtent);
  final itemWidth = (crossAxisExtent - (gridSpacing * (columns - 1))) / columns;
  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: columns,
    crossAxisSpacing: gridSpacing,
    mainAxisSpacing: gridSpacing,
    mainAxisExtent: (itemWidth * 9 / 16) + gridCaptionExtent(context),
  );
}

SliverGridDelegate galleryGridDelegate(
  BuildContext context,
  double crossAxisExtent,
) {
  final columns = gridColumnCount(crossAxisExtent);
  final itemWidth = (crossAxisExtent - (gridSpacing * (columns - 1))) / columns;
  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: columns,
    crossAxisSpacing: gridSpacing,
    mainAxisSpacing: gridSpacing,
    mainAxisExtent: itemWidth + gridCaptionExtent(context, base: 66),
  );
}
