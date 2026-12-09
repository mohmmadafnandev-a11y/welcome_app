import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/core/config/app_environment.dart';
import 'package:stillcraft/services/auth/auth_providers.dart';
import 'package:stillcraft/services/profile/profile_providers.dart';
import 'package:stillcraft/features/projects/application/project_providers.dart';
import 'package:stillcraft/features/projects/data/project_failures.dart';
import 'package:stillcraft/features/projects/domain/project_input.dart';
import 'package:stillcraft/features/projects/domain/project_preferences.dart';
import 'package:stillcraft/features/projects/domain/reference_file.dart';

import '../support/fakes.dart';

Uint8List pngBytes({int length = 32}) {
  final bytes = Uint8List(length);
  bytes.setAll(0, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  return bytes;
}

void main() {
  group('FakeProjectRepository mirrors persistence rules', () {
    test('create is idempotent on the client project id', () async {
      final repository = FakeProjectRepository();
      const input = ProjectInput(
        videoTitle: 'First title',
        videoDescription: '',
        keywords: ['desk'],
        thumbnailDescription: '',
        style: ProjectStyle.gaming,
        aspectRatio: AspectRatioChoice.portrait,
        imageQuantity: 3,
      );

      await repository.createProject(projectId: 'same-id', input: input);
      await repository.createProject(
        projectId: 'same-id',
        input: input.copyWith(videoTitle: 'Retried title'),
      );

      expect(repository.createCalls, 2);
      expect(repository.projects, hasLength(1));
      expect(repository.projectById('same-id')!.videoTitle, 'Retried title');
      expect(repository.projectById('same-id')!.style, ProjectStyle.gaming);
    });

    test('uploads a reference only after explicit submission', () async {
      final repository = FakeProjectRepository(
        projects: [testProject(id: 'p1')],
      );
      final file = ReferenceFile.memory(bytes: pngBytes(), name: 'face.png');

      final image = await repository.uploadReference(
        projectId: 'p1',
        imageId: 'i1',
        file: file,
        category: ReferenceCategory.character,
      );

      expect(image.kind, ProjectImageKind.uploaded);
      expect(image.category, ReferenceCategory.character);
      expect(image.storagePath, contains('/p1/references/i1.png'));
      expect(repository.uploadedStoragePaths, [image.storagePath]);
      expect(repository.images, hasLength(1));
    });

    test('rejects non-image bytes and files over the size limit', () async {
      final repository = FakeProjectRepository(
        projects: [testProject(id: 'p1')],
      );

      await expectLater(
        repository.uploadReference(
          projectId: 'p1',
          imageId: 'bad',
          file: ReferenceFile.memory(
            bytes: Uint8List.fromList('not an image'.codeUnits),
            name: 'fake.png',
          ),
          category: ReferenceCategory.other,
        ),
        throwsA(
          isA<ProjectFailure>().having(
            (failure) => failure.code,
            'code',
            ProjectFailureCode.validation,
          ),
        ),
      );

      await expectLater(
        repository.uploadReference(
          projectId: 'p1',
          imageId: 'huge',
          file: ReferenceFile(
            name: 'huge.jpg',
            mimeType: 'image/jpeg',
            sizeBytes: 26 * 1024 * 1024,
          ),
          category: ReferenceCategory.other,
        ),
        throwsA(isA<ProjectFailure>()),
      );

      expect(repository.images, isEmpty);
      expect(repository.uploadCalls, 2);
    });

    test('gallery separates kinds and hides other owners', () async {
      final repository = FakeProjectRepository(
        projects: [
          testProject(id: 'p1'),
          testProject(id: 'p2', uid: 'someone-else'),
        ],
        images: [
          testProjectImage(
            id: 'uploaded-1',
            projectId: 'p1',
            kind: ProjectImageKind.uploaded,
          ),
          testProjectImage(
            id: 'generated-1',
            projectId: 'p1',
            kind: ProjectImageKind.generated,
            category: null,
          ),
          testProjectImage(
            id: 'foreign',
            projectId: 'p2',
            uid: 'someone-else',
            kind: ProjectImageKind.uploaded,
          ),
        ],
      );

      final uploaded = await repository.fetchGalleryImages(
        ProjectImageKind.uploaded,
      );
      final generated = await repository.fetchGalleryImages(
        ProjectImageKind.generated,
      );

      expect(uploaded.map((image) => image.id), ['uploaded-1']);
      expect(generated.map((image) => image.id), ['generated-1']);
      expect(uploaded.single.isGenerated, isFalse);
      expect(generated.single.isGenerated, isTrue);
    });

    test('duplicate copies metadata and stored images', () async {
      final source = testProject(
        id: 'source',
        videoTitle: 'Original',
        keywords: ['desk'],
        coverImagePath: 'firebase-uid-1/projects/source/generated/g1.png',
      );
      var copyIndex = 0;
      final repository = FakeProjectRepository(
        projects: [source],
        images: [
          testProjectImage(
            id: 'g1',
            projectId: 'source',
            kind: ProjectImageKind.generated,
            category: null,
            storagePath: 'firebase-uid-1/projects/source/generated/g1.png',
          ),
          testProjectImage(id: 'r1', projectId: 'source'),
        ],
        idGenerator: () => 'copy-image-${++copyIndex}',
      );

      final copy = await repository.duplicateProject(
        projectId: 'source',
        newProjectId: 'copy',
        title: 'Original (Copy)',
      );

      expect(copy.videoTitle, 'Original (Copy)');
      expect(copy.keywords, ['desk']);
      expect(
        copy.coverImagePath,
        'firebase-uid-1/projects/copy/generated/copy-image-1.png',
      );
      expect(repository.copiedStoragePaths, hasLength(2));
      expect(
        repository.images.where((image) => image.projectId == 'copy'),
        hasLength(2),
      );
      expect(repository.projectById('copy'), isNotNull);
    });

    test('archive and restore move between lists', () async {
      final repository = FakeProjectRepository(
        projects: [
          testProject(id: 'p1'),
          testProject(id: 'p2'),
        ],
      );

      await repository.archiveProject('p1');

      expect((await repository.fetchActiveProjects()).map((p) => p.id), ['p2']);
      expect((await repository.fetchArchivedProjects()).map((p) => p.id), [
        'p1',
      ]);

      await repository.unarchiveProject('p1');

      expect((await repository.fetchActiveProjects()).map((p) => p.id), [
        'p1',
        'p2',
      ]);
      expect(await repository.fetchArchivedProjects(), isEmpty);
    });

    test('delete removes metadata and reports storage paths', () async {
      final repository = FakeProjectRepository(
        projects: [testProject(id: 'p1')],
        images: [
          testProjectImage(id: 'r1', projectId: 'p1'),
          testProjectImage(
            id: 'g1',
            projectId: 'p1',
            kind: ProjectImageKind.generated,
          ),
        ],
      );

      await repository.deleteProject('p1');

      expect(repository.projects, isEmpty);
      expect(repository.images, isEmpty);
      expect(repository.removedStoragePaths, hasLength(2));
    });

    test('deleting the cover generated image repairs the cover', () async {
      final repository = FakeProjectRepository(
        projects: [
          testProject(
            id: 'p1',
            coverImagePath: 'uid/projects/p1/generated/g1.png',
          ),
        ],
        images: [
          testProjectImage(
            id: 'g1',
            projectId: 'p1',
            kind: ProjectImageKind.generated,
            storagePath: 'uid/projects/p1/generated/g1.png',
          ),
          testProjectImage(
            id: 'g2',
            projectId: 'p1',
            kind: ProjectImageKind.generated,
            storagePath: 'uid/projects/p1/generated/g2.png',
          ),
        ],
      );

      await repository.deleteImage('g1');

      expect(repository.projectById('p1')!.coverImagePath, contains('g2'));
      expect(
        repository.removedStoragePaths,
        contains('uid/projects/p1/generated/g1.png'),
      );
    });

    test('category updates never touch generated images', () async {
      final repository = FakeProjectRepository(
        projects: [testProject(id: 'p1')],
        images: [
          testProjectImage(id: 'r1', projectId: 'p1'),
          testProjectImage(
            id: 'g1',
            projectId: 'p1',
            kind: ProjectImageKind.generated,
            category: null,
          ),
        ],
      );

      final updated = await repository.updateImageCategory(
        imageId: 'r1',
        category: ReferenceCategory.object,
      );
      expect(updated.category, ReferenceCategory.object);

      await expectLater(
        repository.updateImageCategory(
          imageId: 'g1',
          category: ReferenceCategory.object,
        ),
        throwsA(isA<ProjectFailure>()),
      );
    });
  });

  group('ProjectActions', () {
    ProviderContainer container({
      required FakeProjectRepository projects,
      FakeAuthService? auth,
      FakeProfileService? profile,
    }) {
      return ProviderContainer(
        overrides: testOverrides(
          auth: auth ?? FakeAuthService(user: testUser()),
          profile: profile ?? FakeProfileService(profiles: [testProfile()]),
          projects: projects,
        ),
      );
    }

    test('create, archive and delete invalidate the real lists', () async {
      final projects = FakeProjectRepository(idGenerator: () => 'new-id');
      final scope = container(projects: projects);
      addTearDown(scope.dispose);

      final actions = scope.read(projectActionsProvider);
      final created = await actions.createProject(
        projectId: 'new-id',
        input: const ProjectInput.empty().copyWith(videoTitle: 'Created'),
      );

      expect(created.id, 'new-id');
      expect(projects.projectById('new-id'), isNotNull);

      await actions.archiveProject('new-id');
      expect(projects.projectById('new-id')!.isArchived, isTrue);

      await actions.unarchiveProject('new-id');
      expect(projects.projectById('new-id')!.isArchived, isFalse);

      await actions.deleteProject('new-id');
      expect(projects.projectById('new-id'), isNull);
      expect(projects.deleteCalls, 1);
    });

    test('duplicate uses the injected id generator', () async {
      final projects = FakeProjectRepository(
        projects: [testProject(id: 'source')],
        idGenerator: () => 'copy-image',
      );
      final scope = container(projects: projects);
      addTearDown(scope.dispose);

      final copy = await scope
          .read(projectActionsProvider)
          .duplicateProject(projects.projectById('source')!, title: 'Copy');

      expect(copy.id, startsWith('generated-'));
      expect(copy.videoTitle, 'Copy');
    });

    test('repository is unavailable without backend configuration', () async {
      final scope = ProviderContainer(
        overrides: [
          appEnvironmentProvider.overrideWithValue(
            const AppEnvironment(
              firebaseOptions: null,
              supabaseUrl: '',
              supabaseKey: '',
              googleServerClientId: '',
            ),
          ),
          authServiceProvider.overrideWithValue(
            FakeAuthService(user: testUser()),
          ),
          profileServiceProvider.overrideWithValue(FakeProfileService()),
        ],
      );
      addTearDown(scope.dispose);

      await expectLater(
        scope.read(projectRepositoryProvider).fetchActiveProjects(),
        throwsA(
          isA<ProjectFailure>().having(
            (failure) => failure.code,
            'code',
            ProjectFailureCode.notConfigured,
          ),
        ),
      );
    });
  });
}
