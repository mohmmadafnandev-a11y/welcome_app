import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/core/widgets/buttons/sc_primary_button.dart';
import 'package:stillcraft/features/projects/domain/project_preferences.dart';
import 'package:stillcraft/features/projects/presentation/widgets/project_form_widgets.dart';

import '../support/fakes.dart';

void useTallSurface(WidgetTester tester) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(900, 2200);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> openCreate(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Create thumbnail').first);
  await tester.pumpAndSettle();
}

Future<void> openPicker(WidgetTester tester) async {
  final field = find.byType(StyleSummaryField);
  await tester.ensureVisible(field);
  await tester.pumpAndSettle();
  await tester.tap(field);
  await tester.pumpAndSettle();
}

Finder searchField() => find.byType(TextField).first;

Finder styleTile(String name) =>
    find.descendant(of: find.byType(ListView), matching: find.text(name));

Future<void> chooseStyle(WidgetTester tester, String name) async {
  await tester.enterText(searchField(), name);
  await tester.pumpAndSettle();
  await tester.tap(styleTile(name));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Use this style'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('picker opens from the editor and returns a reference preset', (
    tester,
  ) async {
    useTallSurface(tester);
    final projects = FakeProjectRepository();

    await tester.pumpWidget(
      buildTestApp(
        auth: FakeAuthService(user: testUser()),
        profile: FakeProfileService(profiles: [testProfile()]),
        projects: projects,
      ),
    );
    await tester.pumpAndSettle();
    await openCreate(tester);
    await openPicker(tester);

    expect(find.text('Visual style'), findsOneWidget);
    expect(find.text('Search styles'), findsOneWidget);

    await tester.enterText(searchField(), 'neon');
    await tester.pumpAndSettle();
    expect(styleTile('Neon Noir'), findsOneWidget);
    expect(styleTile('Documentary'), findsNothing);

    await tester.enterText(searchField(), 'no such style');
    await tester.pumpAndSettle();
    expect(find.textContaining('No style matches'), findsOneWidget);

    await chooseStyle(tester, 'Gaming');
    expect(find.text('Gaming'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Picker flow');
    await tester.pumpAndSettle();

    final button = find.widgetWithText(ScPrimaryButton, 'Create project');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(projects.projects.single.style, ProjectStyle.gaming);
    expect(projects.projects.single.styleStorageValue, 'gaming');
  });

  testWidgets('category chips narrow the 24 styles', (tester) async {
    useTallSurface(tester);

    await tester.pumpWidget(
      buildTestApp(
        auth: FakeAuthService(user: testUser()),
        profile: FakeProfileService(profiles: [testProfile()]),
      ),
    );
    await tester.pumpAndSettle();
    await openCreate(tester);
    await openPicker(tester);

    await tester.tap(find.text('Genre'));
    await tester.pumpAndSettle();

    expect(styleTile('Fantasy'), findsOneWidget);
    expect(styleTile('Surreal'), findsOneWidget);
    expect(styleTile('Documentary'), findsNothing);

    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    expect(styleTile('Documentary'), findsOneWidget);
  });

  testWidgets('custom direction is validated and persisted end to end', (
    tester,
  ) async {
    useTallSurface(tester);
    final projects = FakeProjectRepository();

    await tester.pumpWidget(
      buildTestApp(
        auth: FakeAuthService(user: testUser()),
        profile: FakeProfileService(profiles: [testProfile()]),
        projects: projects,
      ),
    );
    await tester.pumpAndSettle();
    await openCreate(tester);
    await tester.enterText(find.byType(TextField).first, 'Custom project');
    await tester.pumpAndSettle();
    await openPicker(tester);

    await tester.tap(find.text('Custom'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, 'ab');
    await tester.tap(find.text('Use custom style'));
    await tester.pumpAndSettle();
    expect(
      find.text('Describe your style in at least 3 characters.'),
      findsOneWidget,
    );

    await tester.enterText(
      find.byType(TextField).last,
      'soft pastel paper-cut',
    );
    await tester.tap(find.text('Use custom style'));
    await tester.pumpAndSettle();

    expect(find.text('soft pastel paper-cut'), findsOneWidget);
    expect(find.text('Custom'), findsOneWidget);

    final button = find.widgetWithText(ScPrimaryButton, 'Create project');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();

    final created = projects.projects.single;
    expect(created.style, ProjectStyle.custom);
    expect(created.customStyleText, 'soft pastel paper-cut');
    expect(created.styleStorageValue, 'custom:soft pastel paper-cut');
    expect(created.styleLabel, 'soft pastel paper-cut');
  });

  testWidgets('a preset can replace a custom direction', (tester) async {
    useTallSurface(tester);
    final projects = FakeProjectRepository();

    await tester.pumpWidget(
      buildTestApp(
        auth: FakeAuthService(user: testUser()),
        profile: FakeProfileService(profiles: [testProfile()]),
        projects: projects,
      ),
    );
    await tester.pumpAndSettle();
    await openCreate(tester);
    await tester.enterText(find.byType(TextField).first, 'Escape custom');
    await tester.pumpAndSettle();
    await openPicker(tester);

    await tester.tap(find.text('Custom'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'abandoned direction');
    await tester.pumpAndSettle();

    await chooseStyle(tester, 'Cinematic');
    expect(find.text('Cinematic'), findsOneWidget);

    final button = find.widgetWithText(ScPrimaryButton, 'Create project');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();

    final created = projects.projects.single;
    expect(created.style, ProjectStyle.cinematic);
    expect(created.customStyleText, isEmpty);
    expect(created.styleStorageValue, 'cinematic');
  });

  testWidgets('random picks and shows one of the 24 presets', (tester) async {
    useTallSurface(tester);

    await tester.pumpWidget(
      buildTestApp(
        auth: FakeAuthService(user: testUser()),
        profile: FakeProfileService(profiles: [testProfile()]),
      ),
    );
    await tester.pumpAndSettle();
    await openCreate(tester);
    await openPicker(tester);

    await tester.tap(find.text('Random'));
    await tester.pumpAndSettle();

    final message = tester
        .widget<Text>(find.textContaining('Random picked'))
        .data!;
    final label = RegExp(r'^Random picked (.+)\.$')
        .firstMatch(message)!
        .group(1)!;

    await tester.tap(find.text('Use this style'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Random picked'), findsNothing);
    expect(find.text(label), findsOneWidget);
  });

  testWidgets('AI recommended explains that the planner chooses', (
    tester,
  ) async {
    useTallSurface(tester);

    await tester.pumpWidget(
      buildTestApp(
        auth: FakeAuthService(user: testUser()),
        profile: FakeProfileService(profiles: [testProfile()]),
      ),
    );
    await tester.pumpAndSettle();
    await openCreate(tester);
    await openPicker(tester);

    await tester.tap(find.text('AI Recommended'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('The planner analyses your title'),
      findsOneWidget,
    );

    await tester.tap(find.text('Use this style'));
    await tester.pumpAndSettle();

    expect(find.text('AI Recommended'), findsOneWidget);
    expect(
      find.textContaining('The planner picks the most suitable'),
      findsOneWidget,
    );
  });

  testWidgets('picker stays usable at 320dp in dark mode at 1.3x text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    await tester.pumpWidget(
      buildTestApp(
        auth: FakeAuthService(user: testUser()),
        profile: FakeProfileService(profiles: [testProfile()]),
      ),
    );
    await tester.pumpAndSettle();
    await openCreate(tester);
    await openPicker(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Visual style'), findsOneWidget);

    await tester.drag(find.text('AI Recommended'), const Offset(-320, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Custom'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Use custom style'), findsOneWidget);
  });
}
