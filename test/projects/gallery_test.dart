import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/core/glass/glass_nav_bar.dart';
import 'package:stillcraft/features/projects/data/project_failures.dart';
import 'package:stillcraft/features/projects/domain/project_preferences.dart';

import '../support/fakes.dart';

void useLargeSurface(WidgetTester tester) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(900, 1600);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> openGallery(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(GlassNavBar),
      matching: find.text('Gallery'),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('generated and uploaded images never mix', (tester) async {
    useLargeSurface(tester);
    final projects = FakeProjectRepository(
      projects: [testProject(id: 'p1', videoTitle: 'Gallery project')],
      images: [
        testProjectImage(
          id: 'generated-1',
          projectId: 'p1',
          kind: ProjectImageKind.generated,
          category: null,
          createdAt: DateTime(2026, 12, 8, 12),
        ),
        testProjectImage(
          id: 'uploaded-1',
          projectId: 'p1',
          kind: ProjectImageKind.uploaded,
          category: ReferenceCategory.background,
          createdAt: DateTime(2026, 12, 7, 12),
        ),
      ],
    );

    await tester.pumpWidget(
      buildTestApp(
        auth: FakeAuthService(user: testUser()),
        profile: FakeProfileService(profiles: [testProfile()]),
        projects: projects,
      ),
    );
    await tester.pumpAndSettle();
    await openGallery(tester);

    expect(find.text('Gallery'), findsWidgets);
    expect(find.text('Gallery project'), findsOneWidget);
    expect(find.text('Reference'), findsNothing);
    expect(find.textContaining('Generated ·'), findsOneWidget);

    await tester.tap(find.text('Uploaded'));
    await tester.pumpAndSettle();

    expect(find.text('Gallery project'), findsOneWidget);
    expect(find.text('Reference'), findsOneWidget);
    expect(find.textContaining('Background ·'), findsOneWidget);
    expect(find.textContaining('Generated ·'), findsNothing);
  });

  testWidgets('empty tabs explain what belongs there', (tester) async {
    useLargeSurface(tester);

    await tester.pumpWidget(
      buildTestApp(
        auth: FakeAuthService(user: testUser()),
        profile: FakeProfileService(profiles: [testProfile()]),
      ),
    );
    await tester.pumpAndSettle();
    await openGallery(tester);

    expect(find.text('No generated thumbnails yet'), findsOneWidget);
    expect(
      find.textContaining('generation is available in a later phase'),
      findsOneWidget,
    );

    await tester.tap(find.text('Uploaded'));
    await tester.pumpAndSettle();

    expect(find.text('No uploaded images'), findsOneWidget);
    expect(find.textContaining('Reference photos you upload'), findsOneWidget);
  });

  testWidgets('gallery surfaces backend errors with retry', (tester) async {
    useLargeSurface(tester);
    final projects = FakeProjectRepository()
      ..galleryFailure = const ProjectFailure(
        ProjectFailureCode.unauthorized,
        'Your session has expired. Sign in again.',
      );

    await tester.pumpWidget(
      buildTestApp(
        auth: FakeAuthService(user: testUser()),
        profile: FakeProfileService(profiles: [testProfile()]),
        projects: projects,
      ),
    );
    await tester.pumpAndSettle();
    await openGallery(tester);

    expect(find.text('Images could not load'), findsOneWidget);
    expect(
      find.text('Your session has expired. Sign in again.'),
      findsOneWidget,
    );

    projects.galleryFailure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Images could not load'), findsNothing);
    expect(find.text('No generated thumbnails yet'), findsOneWidget);
  });
}
