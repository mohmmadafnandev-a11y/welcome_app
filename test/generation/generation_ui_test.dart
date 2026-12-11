import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod/misc.dart' show Override;
import 'package:stillcraft/core/widgets/buttons/sc_icon_button.dart';
import 'package:stillcraft/core/widgets/buttons/sc_primary_button.dart';
import 'package:stillcraft/features/generation/application/image_export_service.dart';
import 'package:stillcraft/features/generation/application/mask_renderer.dart';
import 'package:stillcraft/features/generation/domain/generation_job.dart';
import 'package:stillcraft/features/generation/presentation/widgets/before_after_slider.dart';
import 'package:stillcraft/features/home/presentation/home_screen.dart';
import 'package:stillcraft/features/projects/domain/project_preferences.dart';

import '../support/fakes.dart';

void useSurface(
  WidgetTester tester, {
  double width = 900,
  double height = 1600,
}) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = Size(width, height);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> openApp(
  WidgetTester tester, {
  required FakeAuthService auth,
  required FakeProfileService profile,
  FakeProjectRepository? projects,
  FakeGenerationRepository? generation,
  FakeImageExportService? export,
  String Function()? nextId,
  List<Override> extraOverrides = const [],
  bool settle = true,
}) async {
  await tester.pumpWidget(
    buildTestApp(
      auth: auth,
      profile: profile,
      projects: projects,
      generation: generation,
      export: export,
      nextId: nextId,
      extraOverrides: extraOverrides,
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
  }
}

GoRouter routerOf(WidgetTester tester) {
  return GoRouter.of(tester.element(find.byType(HomeScreen)));
}

Future<void> disposeApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

FakeGenerationRepository generationWith({
  String status = 'generating',
  int completed = 0,
  int failed = 0,
  int requested = 2,
  String? errorMessage,
  DateTime? updatedAt,
}) {
  final repository = FakeGenerationRepository();
  repository.seedJob(
    testGenerationJob(
      status: GenerationJobStatus.fromStorage(status),
      requestedCount: requested,
      completedCount: completed,
      failedCount: failed,
      errorMessage: errorMessage,
      updatedAt: updatedAt ?? DateTime.now(),
      createdAt: DateTime.now().subtract(const Duration(minutes: 1)),
    ),
  );
  return repository;
}

ScIconButton iconButton(WidgetTester tester, String tooltip) {
  return tester.widget<ScIconButton>(
    find.ancestor(
      of: find.byTooltip(tooltip),
      matching: find.byType(ScIconButton),
    ),
  );
}

void main() {
  testWidgets('Home shows the real stage and counts for an active job', (
    tester,
  ) async {
    useSurface(tester);
    final generation = generationWith(completed: 1, requested: 2);

    await openApp(
      tester,
      auth: FakeAuthService(user: testUser()),
      profile: FakeProfileService(profiles: [testProfile()]),
      generation: generation,
      settle: false,
    );
    await tester.pump(const Duration(milliseconds: 40));

    expect(find.text('Generation'), findsOneWidget);
    expect(find.text('In progress'), findsOneWidget);
    expect(find.text('Creating thumbnails · 1 of 2 ready'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pump(const Duration(milliseconds: 40));
    expect(generation.cancelCalls, 1);

    await disposeApp(tester);
  });

  testWidgets('Home recovers a stale active job only', (tester) async {
    useSurface(tester);
    final generation = generationWith(
      updatedAt: DateTime.now().subtract(const Duration(minutes: 3)),
    );

    await openApp(
      tester,
      auth: FakeAuthService(user: testUser()),
      profile: FakeProfileService(profiles: [testProfile()]),
      generation: generation,
      settle: false,
    );
    await tester.pump(const Duration(milliseconds: 40));

    expect(generation.resumeCalls, 1);
    await disposeApp(tester);
  });

  testWidgets('partial failure is shown, preserved and retryable', (
    tester,
  ) async {
    useSurface(tester);
    final repository = FakeGenerationRepository();
    repository.seedJob(
      testGenerationJob(
        status: GenerationJobStatus.partiallyCompleted,
        requestedCount: 2,
        completedCount: 1,
        failedCount: 1,
        errorMessage:
            'One variation failed. Retry it without losing the other.',
        updatedAt: DateTime.now(),
      ),
      outputs: [
        testGenerationOutput(),
        testGenerationOutput(
          id: 'job-1-v2',
          variationIndex: 2,
          status: GenerationOutputStatus.failed,
          imageId: null,
        ),
      ],
    );

    await openApp(
      tester,
      auth: FakeAuthService(user: testUser()),
      profile: FakeProfileService(profiles: [testProfile()]),
      generation: repository,
    );

    expect(find.text('Needs attention'), findsOneWidget);
    expect(
      find.text('One variation failed. Retry it without losing the other.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Retry failed'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(repository.retryCalls, 1);
    await disposeApp(tester);
  });

  testWidgets(
    'project generate sheet starts a real job from project settings',
    (tester) async {
      useSurface(tester);
      final projects = FakeProjectRepository(
        projects: [
          testProject(
            id: 'project-1',
            videoTitle: 'Generate me',
            imageQuantity: 2,
            keywords: const ['desk'],
          ),
        ],
      );
      final generation = FakeGenerationRepository()..startRequestedCount = 2;

      await openApp(
        tester,
        auth: FakeAuthService(user: testUser()),
        profile: FakeProfileService(profiles: [testProfile()]),
        projects: projects,
        generation: generation,
      );
      await tester.tap(find.text('Generate me'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.widgetWithText(ScPrimaryButton, 'Generate thumbnails'),
      );
      await tester.pumpAndSettle();

      expect(find.text('2 variations'), findsOneWidget);
      expect(find.text('16:9'), findsWidgets);
      expect(find.text('Cinematic'), findsWidgets);

      await tester.tap(
        find.widgetWithText(ScPrimaryButton, 'Start generation'),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(generation.startCalls, 1);
      expect(
        find.text('Generation started. Progress stays visible on Home.'),
        findsOneWidget,
      );
      await disposeApp(tester);
    },
  );

  testWidgets('save and share use the export service and survive denial', (
    tester,
  ) async {
    useSurface(tester);
    final projects = FakeProjectRepository(
      projects: [testProject(id: 'project-1', videoTitle: 'Viewer project')],
      images: [
        testProjectImage(
          id: 'image-generated-1',
          projectId: 'project-1',
          kind: ProjectImageKind.generated,
        ),
      ],
    );
    final export = FakeImageExportService();

    await openApp(
      tester,
      auth: FakeAuthService(user: testUser()),
      profile: FakeProfileService(profiles: [testProfile()]),
      projects: projects,
      export: export,
    );
    routerOf(tester).go('/images/image-generated-1');
    await tester.pumpAndSettle();

    expect(find.text('Viewer project'), findsOneWidget);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(export.saveCalls, 1);
    expect(export.lastFileName, endsWith('.png'));
    expect(find.text('Saved to the StillCraft album.'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    export.failNext = const ExportFailure(
      ExportFailureCode.permissionDenied,
      'Photos permission was denied. Allow it in Settings to save.',
    );
    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();
    expect(export.shareCalls, 1);
    expect(
      find.text('Photos permission was denied. Allow it in Settings to save.'),
      findsOneWidget,
    );

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Info'));
    await tester.pumpAndSettle();
    expect(find.text('Thumbnail information'), findsOneWidget);
    expect(find.textContaining('private to your account'), findsOneWidget);

    await disposeApp(tester);
  });

  testWidgets(
    'editor validates, uploads a mask, guards double submit and keeps changes',
    (tester) async {
      useSurface(tester);
      final projects = FakeProjectRepository(
        projects: [testProject(id: 'project-1', videoTitle: 'Edit me')],
        images: [
          testProjectImage(
            id: 'image-generated-1',
            projectId: 'project-1',
            kind: ProjectImageKind.generated,
          ),
          testProjectImage(
            id: 'image-generated-2',
            projectId: 'project-1',
            kind: ProjectImageKind.generated,
            parentImageId: 'image-generated-1',
          ),
        ],
      );
      final generation = FakeGenerationRepository();
      final export = FakeImageExportService(
        bytes: await tester.runAsync(
          () =>
              renderMaskPng(imageSize: const Size(320, 180), strokes: const []),
        ),
      );
      final ids = <String>['job-1', 'req-1'];

      await openApp(
        tester,
        auth: FakeAuthService(user: testUser()),
        profile: FakeProfileService(profiles: [testProfile()]),
        projects: projects,
        generation: generation,
        export: export,
        nextId: () => ids.isEmpty ? 'fallback-id' : ids.removeAt(0),
      );
      final router = routerOf(tester);
      router.go('/images/image-generated-1/edit');
      await tester.pump();
      for (var attempt = 0; attempt < 10; attempt++) {
        if (find.byType(TextField).evaluate().isNotEmpty) break;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
      }
      expect(find.byType(TextField), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'bad');
      await tester.tap(find.widgetWithText(ScPrimaryButton, 'Apply edit'));
      await tester.pumpAndSettle();
      expect(
        find.text('Describe the change in at least 5 characters.'),
        findsOneWidget,
      );
      expect(generation.editCalls, 0);

      await tester.enterText(
        find.byType(TextField),
        'Replace the sky with a storm.',
      );
      final canvas = find
          .descendant(
            of: find.byType(InteractiveViewer),
            matching: find.byType(GestureDetector),
          )
          .first;
      await tester.drag(canvas, const Offset(40, 20));
      await tester.pump();

      expect(iconButton(tester, 'Undo stroke').onPressed, isNotNull);
      await tester.tap(find.byTooltip('Undo stroke'));
      await tester.pump();
      expect(iconButton(tester, 'Undo stroke').onPressed, isNull);
      expect(iconButton(tester, 'Redo stroke').onPressed, isNotNull);
      await tester.tap(find.byTooltip('Redo stroke'));
      await tester.pump();
      expect(iconButton(tester, 'Undo stroke').onPressed, isNotNull);
      await tester.tap(find.byTooltip('Clear selection'));
      await tester.pump();
      expect(iconButton(tester, 'Undo stroke').onPressed, isNull);

      generation.editGate = Completer<void>();
      await tester.tap(find.widgetWithText(ScPrimaryButton, 'Apply edit'));
      await tester.pump();
      expect(generation.editCalls, 1);
      expect(find.text('Starting edit…'), findsOneWidget);

      await tester.tap(find.widgetWithText(ScPrimaryButton, 'Starting edit…'));
      await tester.pump();
      expect(generation.editCalls, 1);

      generation.editGate!.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Applying edit'), findsOneWidget);
      expect(generation.uploadCalls, 0);

      final job = generation.jobs['job-1']!;
      generation.seedJob(
        job.copyWith(
          status: GenerationJobStatus.completed,
          completedCount: 1,
          finishedAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
        outputs: [
          testGenerationOutput(
            id: 'job-1-v1',
            jobId: 'job-1',
            projectId: 'project-1',
            imageId: 'image-generated-2',
            parentImageId: 'image-generated-1',
            instruction: 'Replace the sky with a storm.',
          ),
        ],
      );
      generation.emit('job-1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(BeforeAfterSlider), findsOneWidget);
      expect(find.text('Keep changes'), findsOneWidget);
      expect(find.text('Replace the sky with a storm.'), findsOneWidget);

      await tester.tap(find.widgetWithText(ScPrimaryButton, 'Keep changes'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 100));

      expect(generation.keepCalls, 1);
      expect(generation.keptEditIds, ['job-1-edit']);
      expect(find.text('Edit kept as the project thumbnail.'), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);

      await disposeApp(tester);
    },
  );

  testWidgets('editing history lists real completed and failed edits', (
    tester,
  ) async {
    useSurface(tester);
    final projects = FakeProjectRepository(
      projects: [testProject(id: 'project-1')],
      images: [
        testProjectImage(
          id: 'image-generated-1',
          projectId: 'project-1',
          kind: ProjectImageKind.generated,
        ),
        testProjectImage(
          id: 'image-generated-2',
          projectId: 'project-1',
          kind: ProjectImageKind.generated,
          parentImageId: 'image-generated-1',
        ),
      ],
    );
    final generation = FakeGenerationRepository();
    generation.seedEdit(
      testImageEdit(
        instruction: 'Brighten the background.',
        keptAt: DateTime(2026, 12, 10, 11),
      ),
    );
    generation.seedEdit(
      testImageEdit(
        id: 'job-2-edit',
        jobId: 'job-2',
        instruction: 'Add a red arrow.',
        resultImageId: null,
        status: 'failed',
        errorCode: 'provider_error',
        errorMessage: 'Provider rejected it.',
      ),
    );

    await openApp(
      tester,
      auth: FakeAuthService(user: testUser()),
      profile: FakeProfileService(profiles: [testProfile()]),
      projects: projects,
      generation: generation,
    );
    routerOf(tester).go('/images/image-generated-2');
    await tester.pumpAndSettle();

    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();

    expect(find.text('Editing history'), findsOneWidget);
    expect(find.text('Brighten the background.'), findsOneWidget);
    expect(find.text('Add a red arrow.'), findsOneWidget);
    expect(find.textContaining('Completed'), findsOneWidget);
    expect(find.textContaining('Failed'), findsOneWidget);
    expect(find.text('Open result'), findsOneWidget);

    await disposeApp(tester);
  });

  for (final width in <double>[320, 360, 393, 430, 900]) {
    testWidgets(
      'viewer and project render at ${width.toInt()}dp and 1.3x text',
      (tester) async {
        useSurface(tester, width: width, height: 1600);
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        final projects = FakeProjectRepository(
          projects: [testProject(id: 'project-1', videoTitle: 'Responsive')],
          images: [
            testProjectImage(
              id: 'image-generated-1',
              projectId: 'project-1',
              kind: ProjectImageKind.generated,
            ),
          ],
        );
        final generation = FakeGenerationRepository();
        generation.seedJob(
          testGenerationJob(
            status: GenerationJobStatus.partiallyCompleted,
            requestedCount: 2,
            completedCount: 1,
            failedCount: 1,
            projectTitle: 'Responsive',
            updatedAt: DateTime.now(),
          ),
          outputs: [
            testGenerationOutput(),
            testGenerationOutput(
              id: 'job-1-v2',
              variationIndex: 2,
              status: GenerationOutputStatus.failed,
              imageId: null,
            ),
          ],
        );

        await openApp(
          tester,
          auth: FakeAuthService(user: testUser()),
          profile: FakeProfileService(profiles: [testProfile()]),
          projects: projects,
          generation: generation,
        );
        final router = routerOf(tester);
        router.go('/images/image-generated-1');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Save'), findsOneWidget);

        router.go('/projects/project-1');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 40));
        await tester.pump(const Duration(milliseconds: 40));
        expect(tester.takeException(), isNull);
        expect(find.text('Generated variations'), findsOneWidget);

        await disposeApp(tester);
      },
    );
  }
}
