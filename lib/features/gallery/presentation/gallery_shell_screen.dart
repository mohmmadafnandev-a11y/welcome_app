import 'package:flutter/material.dart';

import '../../../core/widgets/layout/sc_page.dart';
import '../../../core/widgets/selection/sc_segmented_control.dart';
import '../../../core/widgets/states/sc_empty_state.dart';

class GalleryShellScreen extends StatefulWidget {
  const GalleryShellScreen({super.key});

  @override
  State<GalleryShellScreen> createState() => _GalleryShellScreenState();
}

class _GalleryShellScreenState extends State<GalleryShellScreen> {
  int _segment = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ScResponsivePage(
      children: [
        Text('Gallery', style: theme.textTheme.headlineLarge),
        const SizedBox(height: 20),
        ScSegmentedControl(
          segments: const ['Generated', 'Uploaded'],
          selectedIndex: _segment,
          onChanged: (index) => setState(() => _segment = index),
        ),
        const SizedBox(height: 24),
        if (_segment == 0)
          const ScEmptyState(
            icon: Icons.photo_library_outlined,
            title: 'No generated thumbnails yet',
            message: 'Thumbnails you generate will appear here.',
          )
        else
          const ScEmptyState(
            icon: Icons.image_outlined,
            title: 'No uploaded references yet',
            message: 'Images you upload as references will appear here.',
          ),
      ],
    );
  }
}
