import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/core/widgets/media/sc_project_card.dart';
import 'package:stillcraft/features/projects/data/project_failures.dart';

import '../support/fakes.dart';

void useLargeSurface(WidgetTester tester) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(900, 1600);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('home shows persisted projects and opens details', (
    tester,
  ) async {
    useLargeSurface(tester);
    final projects = FakeProjectRepository(
      projects: [testProject(id: 'p1', videoTitle: 'Studio lighting tour')],
    );

    await tester.pumpWidget(
      buildTestApp(
        auth: FakeAuthService(user: testUser()),
        profile: FakeProfileService(profiles: [testProfile()]),
        projects: projects,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Recent projects'), findsOneWidget);
    expect(find.byType(ScProjectCard), findsOneWidget);
    expect(find.text('Studio lighting tour'), findsOneWidget);
    expect(find.text('1 draft'), findsOneWidget);
    expect(find.text('No projects yet'), findsNothing);

    await tester.tap(find.text('Studio lighting tour'));
    await tester.pumpAndSettle();

    expect(find.text('Project information'), findsOneWidget);
    expect(find.text('Draft'), findsWidgets);
  });

  testWidgets('home empty state is truthful and the FAB opens create', (
    tester,
  ) async {
    useLargeSurface(tester);

    await tester.pumpWidget(
      buildTestApp(
        auth: FakeAuthService(user: testUser()),
        profile: FakeProfileService(profiles: [testProfile()]),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No projects yet'), findsOneWidget);
    expect(
      find.text('Create your first thumbnail to get started.'),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Create thumbnail').first);
    await tester.pumpAndSettle();

    expect(find.text('New project'), findsOneWidget);
    expect(
      find.textContaining('Generation is not available yet'),
      findsOneWidget,
    );
  });

  testWidgets('home surfaces repository failure instead of fake projects', (
    tester,
  ) async {
    useLargeSurface(tester);
    final projects = FakeProjectRepository()
      ..activeFailure = const ProjectFailure(
        ProjectFailureCode.network,
        'No connection. Check your network and try again.',
      );

    await tester.pumpWidget(
      buildTestApp(
        auth: FakeAuthService(user: testUser()),
        profile: FakeProfileService(profiles: [testProfile()]),
        projects: projects,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Projects could not load'), findsOneWidget);
    expect(
      find.text('No connection. Check your network and try again.'),
      findsOneWidget,
    );
    expect(find.byType(ScProjectCard), findsNothing);
    expect(find.text('No projects yet'), findsNothing);
  });

  testWidgets('long press opens the glass menu with all project actions', (
    tester,
  ) async {
    useLargeSurface(tester);
    final projects = FakeProjectRepository(
      projects: [testProject(id: 'p1', videoTitle: 'Menu target')],
    );

    await tester.pumpWidget(
      buildTestApp(
        auth: FakeAuthService(user: testUser()),
        profile: FakeProfileService(profiles: [testProfile()]),
        projects: projects,
      ),
    );
    await tester.pumpAndSettle();

    await tester.longPress(find.text('Menu target'));
    await tester.pumpAndSettle();

    expect(find.text('Open'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Duplicate'), findsOneWidget);
    expect(find.text('Archive'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('Project information'), findsOneWidget);
  });
}
