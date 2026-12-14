import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/core/widgets/buttons/sc_primary_button.dart';
import 'package:stillcraft/features/projects/data/project_failures.dart';
import 'package:stillcraft/features/projects/domain/project_preferences.dart';
import 'package:stillcraft/features/projects/domain/reference_file.dart';
import 'package:stillcraft/features/projects/presentation/widgets/project_form_widgets.dart';

import '../support/fakes.dart';

final Uint8List onePixelPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

void useLargeSurface(WidgetTester tester) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(900, 2200);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> openCreate(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Create thumbnail').first);
  await tester.pumpAndSettle();
}

Finder titleField() => find.byType(TextField).first;

void main() {
  testWidgets('empty submit stays local and never persists', (tester) async {
    useLargeSurface(tester);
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

    await tester.tap(find.widgetWithText(ScPrimaryButton, 'Create project'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Add a title, reference image, keyword or description before creating.',
      ),
      findsOneWidget,
    );
    expect(projects.createCalls, 0);
    expect(projects.uploadCalls, 0);
  });

  testWidgets('keywords add and remove in place', (tester) async {
    useLargeSurface(tester);

    await tester.pumpWidget(
      buildTestApp(
        auth: FakeAuthService(user: testUser()),
        profile: FakeProfileService(profiles: [testProfile()]),
      ),
    );
    await tester.pumpAndSettle();
    await openCreate(tester);

    final field = find.ancestor(
      of: find.byTooltip('Add keyword'),
      matching: find.byType(TextField),
    );
    await tester.enterText(field, '  desk   setup  ');
    await tester.tap(find.byTooltip('Add keyword'));
    await tester.pumpAndSettle();

    expect(find.text('desk setup'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Remove keyword desk setup'));
    await tester.pumpAndSettle();

    expect(find.text('desk setup'), findsNothing);
  });

  testWidgets('create stores preferences and uploads references on submit', (
    tester,
  ) async {
    useLargeSurface(tester);
    final projects = FakeProjectRepository();
    final picker = FakeImagePickerService(
      files: [ReferenceFile.memory(bytes: onePixelPng, name: 'face.png')],
    );

    await tester.pumpWidget(
      buildTestApp(
        auth: FakeAuthService(user: testUser()),
        profile: FakeProfileService(profiles: [testProfile()]),
        projects: projects,
        picker: picker,
        nextId: () => 'draft-1',
      ),
    );
    await tester.pumpAndSettle();
    await openCreate(tester);

    await tester.enterText(titleField(), 'My real title');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add reference images'));
    await tester.pumpAndSettle();

    expect(picker.pickCalls, 1);
    expect(projects.uploadCalls, 0);
    expect(find.text('1 / 20'), findsOneWidget);

    await tester.tap(find.byType(StyleSummaryField));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Gaming');
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(ListView), matching: find.text('Gaming')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use this style'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('3X'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ScPrimaryButton, 'Create project'));
    await tester.pumpAndSettle();

    expect(projects.createCalls, 1);
    expect(projects.uploadCalls, 1);

    final created = projects.projectById('draft-1');
    expect(created, isNotNull);
    expect(created!.videoTitle, 'My real title');
    expect(created.style, ProjectStyle.gaming);
    expect(created.imageQuantity, 3);
    expect(created.keywords, isEmpty);

    final image = projects.images.single;
    expect(image.kind, ProjectImageKind.uploaded);
    expect(image.category, ReferenceCategory.character);
    expect(image.storagePath, contains('/references/'));

    expect(find.text('Project information'), findsOneWidget);
  });

  testWidgets('duplicate taps during submit create one project', (
    tester,
  ) async {
    useLargeSurface(tester);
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

    await tester.enterText(titleField(), 'Single submit');
    await tester.pumpAndSettle();

    final button = find.widgetWithText(ScPrimaryButton, 'Create project');
    await tester.tap(button);
    await tester.tap(button, warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(projects.createCalls, 1);
    expect(projects.projects, hasLength(1));
  });

  testWidgets('picker failure is reported without creating a project', (
    tester,
  ) async {
    useLargeSurface(tester);
    final projects = FakeProjectRepository();
    final picker = FakeImagePickerService()..error = Exception('picker failed');

    await tester.pumpWidget(
      buildTestApp(
        auth: FakeAuthService(user: testUser()),
        profile: FakeProfileService(profiles: [testProfile()]),
        projects: projects,
        picker: picker,
      ),
    );
    await tester.pumpAndSettle();
    await openCreate(tester);

    await tester.tap(find.text('Add reference images'));
    await tester.pumpAndSettle();

    expect(
      find.text('The image picker could not be opened. Try again.'),
      findsOneWidget,
    );
    expect(projects.uploadCalls, 0);
    expect(projects.createCalls, 0);
  });

  testWidgets('unsupported files are skipped with a readable reason', (
    tester,
  ) async {
    useLargeSurface(tester);
    final picker = FakeImagePickerService(
      files: [
        ReferenceFile(name: 'notes.txt', mimeType: 'text/plain', sizeBytes: 10),
      ],
    );

    await tester.pumpWidget(
      buildTestApp(
        auth: FakeAuthService(user: testUser()),
        profile: FakeProfileService(profiles: [testProfile()]),
        picker: picker,
      ),
    );
    await tester.pumpAndSettle();
    await openCreate(tester);

    await tester.tap(find.text('Add reference images'));
    await tester.pumpAndSettle();

    expect(find.textContaining('not a supported image'), findsOneWidget);
    expect(find.text('0 / 20'), findsOneWidget);
  });

  testWidgets('failed upload keeps the project and retry completes it', (
    tester,
  ) async {
    useLargeSurface(tester);
    final projects = FakeProjectRepository()
      ..failNextUpload = const ProjectFailure(
        ProjectFailureCode.storage,
        'The image could not be uploaded. Check your connection and retry.',
      );
    final picker = FakeImagePickerService(
      files: [ReferenceFile.memory(bytes: onePixelPng, name: 'retry.png')],
    );

    await tester.pumpWidget(
      buildTestApp(
        auth: FakeAuthService(user: testUser()),
        profile: FakeProfileService(profiles: [testProfile()]),
        projects: projects,
        picker: picker,
      ),
    );
    await tester.pumpAndSettle();
    await openCreate(tester);

    await tester.enterText(titleField(), 'Partial upload');
    await tester.tap(find.text('Add reference images'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ScPrimaryButton, 'Create project'));
    await tester.pumpAndSettle();

    expect(projects.projects, hasLength(1));
    expect(projects.images, isEmpty);
    expect(find.text('Failed'), findsOneWidget);
    expect(
      find.textContaining('Some reference images could not be uploaded'),
      findsOneWidget,
    );
    expect(find.text('Finish without failed images'), findsOneWidget);

    await tester.tap(
      find.widgetWithText(ScPrimaryButton, 'Retry failed uploads'),
    );
    await tester.pumpAndSettle();

    expect(projects.uploadCalls, 2);
    expect(projects.images, hasLength(1));
    expect(find.text('Project information'), findsOneWidget);
  });
}
