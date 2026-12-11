import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/core/widgets/buttons/sc_primary_button.dart';
import 'package:stillcraft/core/widgets/buttons/sc_secondary_button.dart';
import 'package:stillcraft/features/projects/domain/project_preferences.dart';

import '../support/fakes.dart';

void useLargeSurface(WidgetTester tester) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(900, 2200);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void usePhoneSurface(WidgetTester tester) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(900, 1000);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> openDetails(WidgetTester tester, String title) async {
  await tester.tap(find.text(title));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('details show persisted fields, keywords and references', (
    tester,
  ) async {
    useLargeSurface(tester);
    final projects = FakeProjectRepository(
      projects: [
        testProject(
          id: 'p1',
          videoTitle: 'Details title',
          videoDescription: 'A stored description',
          keywords: ['desk', 'lighting'],
          thumbnailDescription: 'Warm rim light',
          imageQuantity: 4,
        ),
      ],
      images: [
        testProjectImage(
          id: 'r1',
          projectId: 'p1',
          category: ReferenceCategory.background,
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
    await openDetails(tester, 'Details title');

    expect(find.text('Project information'), findsOneWidget);
    expect(find.text('A stored description'), findsOneWidget);
    expect(find.text('Warm rim light'), findsOneWidget);
    expect(find.text('desk'), findsOneWidget);
    expect(find.text('lighting'), findsOneWidget);
    expect(find.text('Cinematic'), findsOneWidget);
    expect(find.text('16:9'), findsOneWidget);
    expect(find.text('4X'), findsOneWidget);
    expect(find.text('Reference images'), findsOneWidget);
    expect(find.text('Background'), findsOneWidget);
  });

  testWidgets('archive requires confirmation and moves the project', (
    tester,
  ) async {
    useLargeSurface(tester);
    final projects = FakeProjectRepository(
      projects: [testProject(id: 'p1', videoTitle: 'Archive me')],
    );

    await tester.pumpWidget(
      buildTestApp(
        auth: FakeAuthService(user: testUser()),
        profile: FakeProfileService(profiles: [testProfile()]),
        projects: projects,
      ),
    );
    await tester.pumpAndSettle();
    await openDetails(tester, 'Archive me');

    await tester.tap(find.widgetWithText(ScSecondaryButton, 'Archive'));
    await tester.pumpAndSettle();

    expect(find.text('Move to archive?'), findsOneWidget);
    expect(projects.archiveCalls, 0);

    await tester.tap(find.widgetWithText(ScPrimaryButton, 'Archive'));
    await tester.pumpAndSettle();

    expect(projects.archiveCalls, 1);
    expect(projects.projectById('p1')!.isArchived, isTrue);
    expect(find.text('No projects yet'), findsOneWidget);
  });

  testWidgets('delete from the long-press menu removes the project', (
    tester,
  ) async {
    usePhoneSurface(tester);
    final projects = FakeProjectRepository(
      projects: [testProject(id: 'p1', videoTitle: 'Delete me')],
      images: [testProjectImage(id: 'r1', projectId: 'p1')],
    );

    await tester.pumpWidget(
      buildTestApp(
        auth: FakeAuthService(user: testUser()),
        profile: FakeProfileService(profiles: [testProfile()]),
        projects: projects,
      ),
    );
    await tester.pumpAndSettle();

    await tester.longPress(find.text('Delete me'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Delete project?'), findsOneWidget);
    expect(projects.deleteCalls, 0);

    await tester.tap(find.widgetWithText(ScPrimaryButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(projects.deleteCalls, 1);
    expect(projects.projects, isEmpty);
    expect(find.text('No projects yet'), findsOneWidget);
  });

  testWidgets('edit updates the persisted project', (tester) async {
    useLargeSurface(tester);
    final projects = FakeProjectRepository(
      projects: [testProject(id: 'p1', videoTitle: 'Before edit')],
    );

    await tester.pumpWidget(
      buildTestApp(
        auth: FakeAuthService(user: testUser()),
        profile: FakeProfileService(profiles: [testProfile()]),
        projects: projects,
      ),
    );
    await tester.pumpAndSettle();
    await openDetails(tester, 'Before edit');

    await tester.tap(find.widgetWithText(ScSecondaryButton, 'Edit project'));
    await tester.pumpAndSettle();

    expect(find.text('Edit project'), findsWidgets);

    await tester.enterText(find.byType(TextField).first, 'After edit');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ScPrimaryButton, 'Save changes'));
    await tester.pumpAndSettle();

    expect(projects.updateCalls, 1);
    expect(projects.projectById('p1')!.videoTitle, 'After edit');
    expect(find.text('After edit'), findsWidgets);
  });
}
