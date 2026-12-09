import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod/misc.dart' show Override;
import 'package:stillcraft/app/stillcraft_app.dart';
import 'package:stillcraft/core/config/app_environment.dart';
import 'package:stillcraft/core/config/failures.dart';
import 'package:stillcraft/features/projects/application/image_picker_service.dart';
import 'package:stillcraft/features/projects/application/project_providers.dart';
import 'package:stillcraft/features/projects/data/project_failures.dart';
import 'package:stillcraft/features/projects/data/project_repository.dart';
import 'package:stillcraft/features/projects/domain/project.dart';
import 'package:stillcraft/features/projects/domain/project_details.dart';
import 'package:stillcraft/features/projects/domain/project_image.dart';
import 'package:stillcraft/features/projects/domain/project_input.dart';
import 'package:stillcraft/features/projects/domain/project_preferences.dart';
import 'package:stillcraft/features/projects/domain/project_validation.dart';
import 'package:stillcraft/features/projects/domain/reference_file.dart';
import 'package:stillcraft/services/auth/auth_providers.dart';
import 'package:stillcraft/services/auth/auth_service.dart';
import 'package:stillcraft/services/profile/profile_providers.dart';
import 'package:stillcraft/services/profile/profile_service.dart';

AppEnvironment testEnvironment() {
  return const AppEnvironment(
    firebaseOptions: FirebaseOptions(
      apiKey: 'test-api-key',
      appId: 'test-app-id',
      messagingSenderId: 'test-sender',
      projectId: 'test-project',
    ),
    supabaseUrl: 'https://test.supabase.co',
    supabaseKey: 'test-publishable-key',
    googleServerClientId: 'test-google-client',
  );
}

AuthUser testUser({
  String uid = 'firebase-uid-1',
  String email = 'creator@stillcraft.studio',
  String displayName = 'Alex Mercer',
  bool verified = true,
  String providerId = 'password',
}) {
  return AuthUser(
    uid: uid,
    email: email,
    displayName: displayName,
    emailVerified: verified,
    providerId: providerId,
  );
}

UserProfile testProfile({
  String uid = 'firebase-uid-1',
  String fullName = 'Alex Mercer',
  String email = 'creator@stillcraft.studio',
  bool termsAccepted = true,
}) {
  return UserProfile(
    uid: uid,
    fullName: fullName,
    email: email,
    provider: 'password',
    emailVerified: true,
    termsAccepted: termsAccepted,
    termsVersion: termsAccepted ? '1.0' : null,
    termsAcceptedAt: termsAccepted ? DateTime(2026, 12, 1) : null,
    createdAt: DateTime(2026, 11, 1),
  );
}

class FakeAuthService implements AuthService {
  FakeAuthService({AuthUser? user}) {
    _user = user;
  }

  final StreamController<AuthUser?> _controller =
      StreamController<AuthUser?>.broadcast();
  AuthUser? _user;

  int signInCalls = 0;
  int registerCalls = 0;
  int googleCalls = 0;
  int verificationCalls = 0;
  int resetCalls = 0;
  int signOutCalls = 0;
  int reloadCalls = 0;

  AuthFailure? failNext;
  bool verifyOnReload = false;

  @override
  Stream<AuthUser?> authStateChanges() async* {
    yield _user;
    yield* _controller.stream;
  }

  @override
  AuthUser? get currentUser => _user;

  void emit(AuthUser? user) {
    _user = user;
    _controller.add(user);
  }

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    signInCalls++;
    if (failNext != null) {
      final failure = failNext!;
      failNext = null;
      throw failure;
    }
    final user = testUser(email: email);
    emit(user);
    return user;
  }

  @override
  Future<AuthUser> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    registerCalls++;
    if (failNext != null) {
      final failure = failNext!;
      failNext = null;
      throw failure;
    }
    final user = testUser(email: email, displayName: fullName, verified: false);
    emit(user);
    return user;
  }

  @override
  Future<AuthUser> signInWithGoogle() async {
    googleCalls++;
    final user = testUser(
      uid: 'google-uid',
      displayName: 'Google Creator',
      providerId: 'google.com',
    );
    emit(user);
    return user;
  }

  @override
  Future<void> sendEmailVerification() async {
    verificationCalls++;
  }

  @override
  Future<AuthUser?> reloadUser() async {
    reloadCalls++;
    final current = _user;
    if (current == null) return null;
    final updated = AuthUser(
      uid: current.uid,
      email: current.email,
      displayName: current.displayName,
      emailVerified: verifyOnReload ? true : current.emailVerified,
      providerId: current.providerId,
    );
    _user = updated;
    return updated;
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    resetCalls++;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    emit(null);
  }
}

class FakeProfileService implements ProfileService {
  FakeProfileService({List<UserProfile> profiles = const []}) {
    for (final profile in profiles) {
      _profiles[profile.uid] = profile;
    }
  }

  final Map<String, UserProfile> _profiles = {};
  int ensureCalls = 0;
  int acceptCalls = 0;
  ProfileFailure? failNext;

  Map<String, UserProfile> get profiles => Map.unmodifiable(_profiles);

  @override
  Future<UserProfile?> fetchProfile(String uid) async => _profiles[uid];

  @override
  Future<UserProfile> ensureProfile(AuthUser user) async {
    ensureCalls++;
    if (failNext != null) {
      final failure = failNext!;
      failNext = null;
      throw failure;
    }
    final existing = _profiles[user.uid];
    if (existing != null) return existing;
    final created = UserProfile(
      uid: user.uid,
      fullName: user.displayName,
      email: user.email,
      provider: user.providerId,
      emailVerified: user.emailVerified,
      termsAccepted: false,
      termsVersion: null,
      termsAcceptedAt: null,
      createdAt: DateTime(2026, 12, 1),
    );
    _profiles[user.uid] = created;
    return created;
  }

  @override
  Future<UserProfile> acceptTerms(String version) async {
    acceptCalls++;
    if (failNext != null) {
      final failure = failNext!;
      failNext = null;
      throw failure;
    }
    final entry = _profiles.entries.first;
    final updated = UserProfile(
      uid: entry.value.uid,
      fullName: entry.value.fullName,
      email: entry.value.email,
      provider: entry.value.provider,
      emailVerified: entry.value.emailVerified,
      termsAccepted: true,
      termsVersion: version,
      termsAcceptedAt: DateTime(2026, 12, 2),
      createdAt: entry.value.createdAt,
    );
    _profiles[entry.key] = updated;
    return updated;
  }
}

Project testProject({
  String id = 'project-1',
  String uid = 'firebase-uid-1',
  String videoTitle = 'How I edit in ten minutes',
  String videoDescription = '',
  List<String> keywords = const [],
  String thumbnailDescription = '',
  ProjectStyle style = ProjectStyle.cinematic,
  AspectRatioChoice aspectRatio = AspectRatioChoice.landscape,
  int imageQuantity = 2,
  String status = 'draft',
  String? coverImagePath,
  DateTime? archivedAt,
  DateTime? createdAt,
  DateTime? updatedAt,
}) {
  final created = createdAt ?? DateTime(2026, 12, 4, 10);
  return Project(
    id: id,
    ownerUid: uid,
    videoTitle: videoTitle,
    videoDescription: videoDescription,
    keywords: keywords,
    thumbnailDescription: thumbnailDescription,
    style: style,
    aspectRatio: aspectRatio,
    imageQuantity: imageQuantity,
    status: status,
    coverImagePath: coverImagePath,
    archivedAt: archivedAt,
    createdAt: created,
    updatedAt: updatedAt ?? created,
  );
}

ProjectImage testProjectImage({
  String id = 'image-1',
  String projectId = 'project-1',
  String uid = 'firebase-uid-1',
  ProjectImageKind kind = ProjectImageKind.uploaded,
  ReferenceCategory? category = ReferenceCategory.character,
  String? storagePath,
  String mimeType = 'image/png',
  int? sizeBytes = 2048,
  int? width = 1280,
  int? height = 720,
  String originalName = 'reference.png',
  DateTime? createdAt,
  String? projectTitle = 'How I edit in ten minutes',
  bool? projectArchived = false,
}) {
  return ProjectImage(
    id: id,
    projectId: projectId,
    ownerUid: uid,
    kind: kind,
    category: category,
    storagePath: storagePath ?? '$uid/projects/$projectId/references/$id.png',
    mimeType: mimeType,
    sizeBytes: sizeBytes,
    width: width,
    height: height,
    originalName: originalName,
    createdAt: createdAt ?? DateTime(2026, 12, 4, 10),
    projectTitle: projectTitle,
    projectArchived: projectArchived,
  );
}

/// In-memory [ProjectRepository] used by widget and unit tests.
///
/// It mirrors the ownership rule of the real repository (the owner is the fake
/// session, never an argument) and records storage operations so tests can
/// assert cleanup behaviour without Supabase credentials.
class FakeProjectRepository implements ProjectRepository {
  FakeProjectRepository({
    List<Project> projects = const [],
    List<ProjectImage> images = const [],
    this.sessionUid = 'firebase-uid-1',
    String Function()? idGenerator,
  }) : _nextId = idGenerator ?? _defaultId {
    for (final project in projects) {
      _projects[project.id] = project;
    }
    for (final image in images) {
      _images[image.id] = image;
    }
  }

  static var _counter = 0;

  static String _defaultId() {
    _counter++;
    return 'generated-$_counter';
  }

  final String sessionUid;
  final String Function() _nextId;
  final Map<String, Project> _projects = {};
  final Map<String, ProjectImage> _images = {};

  final List<String> removedStoragePaths = [];
  final List<String> uploadedStoragePaths = [];
  final List<String> copiedStoragePaths = [];
  final List<String> createdSignedPaths = [];

  int fetchActiveCalls = 0;
  int fetchArchivedCalls = 0;
  int fetchGalleryCalls = 0;
  int createCalls = 0;
  int updateCalls = 0;
  int duplicateCalls = 0;
  int archiveCalls = 0;
  int unarchiveCalls = 0;
  int deleteCalls = 0;
  int uploadCalls = 0;

  ProjectFailure? failNext;
  ProjectFailure? failNextFetch;
  ProjectFailure? failNextUpload;
  ProjectFailure? galleryFailure;
  ProjectFailure? activeFailure;

  List<Project> get projects => _projects.values.toList(growable: false);
  List<ProjectImage> get images => _images.values.toList(growable: false);

  Project? projectById(String id) => _projects[id];
  ProjectImage? imageById(String id) => _images[id];

  void seedProject(Project project) => _projects[project.id] = project;
  void seedImage(ProjectImage image) => _images[image.id] = image;

  void _throwIfFailing(ProjectFailure? failure) {
    if (failure == null) return;
    if (identical(failure, failNext)) failNext = null;
    if (identical(failure, failNextFetch)) failNextFetch = null;
    if (identical(failure, failNextUpload)) failNextUpload = null;
    if (identical(failure, galleryFailure)) galleryFailure = null;
    if (identical(failure, activeFailure)) activeFailure = null;
    throw failure;
  }

  @override
  Future<List<Project>> fetchActiveProjects() async {
    fetchActiveCalls++;
    _throwIfFailing(activeFailure);
    _throwIfFailing(failNextFetch);
    final items = _projects.values
        .where(
          (project) => project.ownerUid == sessionUid && !project.isArchived,
        )
        .toList();
    items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return items;
  }

  @override
  Future<List<Project>> fetchArchivedProjects() async {
    fetchArchivedCalls++;
    _throwIfFailing(failNextFetch);
    final items = _projects.values
        .where(
          (project) => project.ownerUid == sessionUid && project.isArchived,
        )
        .toList();
    items.sort((a, b) => b.archivedAt!.compareTo(a.archivedAt!));
    return items;
  }

  @override
  Future<Project?> fetchProject(String projectId) async {
    _throwIfFailing(failNextFetch);
    final project = _projects[projectId];
    if (project == null || project.ownerUid != sessionUid) return null;
    return project;
  }

  @override
  Future<ProjectDetails?> fetchProjectDetails(String projectId) async {
    final project = await fetchProject(projectId);
    if (project == null) return null;
    return ProjectDetails(project: project, images: await _imagesFor(project));
  }

  @override
  Future<List<ProjectImage>> fetchGalleryImages(ProjectImageKind kind) async {
    fetchGalleryCalls++;
    _throwIfFailing(galleryFailure);
    _throwIfFailing(failNextFetch);
    final items = <ProjectImage>[];
    for (final image in _images.values) {
      if (image.ownerUid != sessionUid || image.kind != kind) continue;
      final project = _projects[image.projectId];
      items.add(
        ProjectImage(
          id: image.id,
          projectId: image.projectId,
          ownerUid: image.ownerUid,
          kind: image.kind,
          category: image.category,
          storagePath: image.storagePath,
          mimeType: image.mimeType,
          sizeBytes: image.sizeBytes,
          width: image.width,
          height: image.height,
          originalName: image.originalName,
          createdAt: image.createdAt,
          projectTitle: project?.videoTitle ?? image.projectTitle,
          projectArchived: project?.isArchived ?? image.projectArchived,
        ),
      );
    }
    items.sort(
      (a, b) =>
          (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)),
    );
    return items;
  }

  Future<List<ProjectImage>> _imagesFor(Project project) async {
    final items = _images.values
        .where(
          (image) =>
              image.projectId == project.id && image.ownerUid == sessionUid,
        )
        .map(
          (image) => ProjectImage(
            id: image.id,
            projectId: image.projectId,
            ownerUid: image.ownerUid,
            kind: image.kind,
            category: image.category,
            storagePath: image.storagePath,
            mimeType: image.mimeType,
            sizeBytes: image.sizeBytes,
            width: image.width,
            height: image.height,
            originalName: image.originalName,
            createdAt: image.createdAt,
            projectTitle: project.videoTitle,
            projectArchived: project.isArchived,
          ),
        )
        .toList();
    items.sort(
      (a, b) =>
          (a.createdAt ?? DateTime(0)).compareTo(b.createdAt ?? DateTime(0)),
    );
    return items;
  }

  @override
  Future<Project> createProject({
    required String projectId,
    required ProjectInput input,
  }) async {
    createCalls++;
    _throwIfFailing(failNext);
    final existing = _projects[projectId];
    if (existing != null && existing.ownerUid != sessionUid) {
      throw const ProjectFailure(
        ProjectFailureCode.conflict,
        'This item already exists. Refresh and try again.',
      );
    }
    final now = DateTime(2026, 12, 9, 12);
    final fields = input.toMap();
    final project = Project(
      id: projectId,
      ownerUid: sessionUid,
      videoTitle: fields['video_title'] as String,
      videoDescription: fields['video_description'] as String,
      keywords: (fields['keywords'] as List).cast<String>(),
      thumbnailDescription: fields['thumbnail_description'] as String,
      style: input.style,
      aspectRatio: input.aspectRatio,
      imageQuantity: input.imageQuantity,
      status: existing?.status ?? 'draft',
      coverImagePath: existing?.coverImagePath,
      archivedAt: existing?.archivedAt,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    _projects[projectId] = project;
    return project;
  }

  @override
  Future<Project> updateProject({
    required String projectId,
    required ProjectInput input,
  }) async {
    updateCalls++;
    _throwIfFailing(failNext);
    final existing = _projects[projectId];
    if (existing == null || existing.ownerUid != sessionUid) {
      throw const ProjectFailure(
        ProjectFailureCode.notFound,
        'This project no longer exists.',
      );
    }
    final fields = input.toMap();
    final updated = existing.copyWith(
      videoTitle: fields['video_title'] as String,
      videoDescription: fields['video_description'] as String,
      keywords: (fields['keywords'] as List).cast<String>(),
      thumbnailDescription: fields['thumbnail_description'] as String,
      style: input.style,
      aspectRatio: input.aspectRatio,
      imageQuantity: input.imageQuantity,
      updatedAt: DateTime(2026, 12, 9, 12),
    );
    _projects[projectId] = updated;
    return updated;
  }

  @override
  Future<Project> duplicateProject({
    required String projectId,
    required String newProjectId,
    required String title,
  }) async {
    duplicateCalls++;
    _throwIfFailing(failNext);
    final source = _projects[projectId];
    if (source == null || source.ownerUid != sessionUid) {
      throw const ProjectFailure(
        ProjectFailureCode.notFound,
        'This project no longer exists.',
      );
    }
    final now = DateTime(2026, 12, 9, 12);
    final cleanTitle = title.trim();
    final copy = Project(
      id: newProjectId,
      ownerUid: sessionUid,
      videoTitle: cleanTitle.isNotEmpty
          ? cleanTitle
          : '${source.displayTitle} (Copy)',
      videoDescription: source.videoDescription,
      keywords: source.keywords,
      thumbnailDescription: source.thumbnailDescription,
      style: source.style,
      aspectRatio: source.aspectRatio,
      imageQuantity: source.imageQuantity,
      status: source.status,
      coverImagePath: null,
      archivedAt: null,
      createdAt: now,
      updatedAt: now,
    );

    final sourceImages = await _imagesFor(source);
    String? coverPath;
    for (final image in sourceImages) {
      final newId = _nextId();
      final extension = image.storagePath.contains('.')
          ? image.storagePath.split('.').last
          : 'png';
      final folder = image.isGenerated ? 'generated' : 'references';
      final path =
          '$sessionUid/projects/$newProjectId/$folder/$newId.$extension';
      copiedStoragePaths.add(image.storagePath);
      _images[newId] = ProjectImage(
        id: newId,
        projectId: newProjectId,
        ownerUid: sessionUid,
        kind: image.kind,
        category: image.category,
        storagePath: path,
        mimeType: image.mimeType,
        sizeBytes: image.sizeBytes,
        width: image.width,
        height: image.height,
        originalName: image.originalName,
        createdAt: now,
        projectTitle: copy.videoTitle,
        projectArchived: false,
      );
      if (image.storagePath == source.coverImagePath) coverPath = path;
    }
    final created = copy.copyWith(coverImagePath: coverPath);
    _projects[newProjectId] = created;
    return created;
  }

  @override
  Future<void> archiveProject(String projectId) async {
    archiveCalls++;
    _throwIfFailing(failNext);
    final project = _requireProject(projectId);
    _projects[projectId] = project.copyWith(archivedAt: DateTime(2026, 12, 9));
  }

  @override
  Future<void> unarchiveProject(String projectId) async {
    unarchiveCalls++;
    _throwIfFailing(failNext);
    final project = _requireProject(projectId);
    _projects[projectId] = project.copyWith(clearArchivedAt: true);
  }

  Project _requireProject(String projectId) {
    final project = _projects[projectId];
    if (project == null || project.ownerUid != sessionUid) {
      throw const ProjectFailure(
        ProjectFailureCode.notFound,
        'This project no longer exists.',
      );
    }
    return project;
  }

  @override
  Future<void> deleteProject(String projectId) async {
    deleteCalls++;
    _throwIfFailing(failNext);
    _requireProject(projectId);
    final paths = _images.values
        .where((image) => image.projectId == projectId)
        .map((image) => image.storagePath)
        .toList();
    _projects.remove(projectId);
    _images.removeWhere((key, image) => image.projectId == projectId);
    removedStoragePaths.addAll(paths);
  }

  @override
  Future<ProjectImage> uploadReference({
    required String projectId,
    required String imageId,
    required ReferenceFile file,
    required ReferenceCategory category,
  }) async {
    uploadCalls++;
    _throwIfFailing(failNextUpload);
    _requireProject(projectId);
    final validation = validateReferenceFile(file);
    if (validation != null) {
      throw ProjectFailure(ProjectFailureCode.validation, validation);
    }
    final bytes = await file.readBytes();
    if (!appearsToBeImageBytes(bytes)) {
      throw ProjectFailure(
        ProjectFailureCode.validation,
        '${file.safeName} is not a readable image file.',
      );
    }
    final mime = canonicalReferenceMimeType(
      mimeType: file.mimeType,
      name: file.name,
    );
    final extension = referenceExtension(mimeType: mime, name: file.name);
    final path =
        '$sessionUid/projects/$projectId/references/$imageId.$extension';
    uploadedStoragePaths.add(path);
    final image = ProjectImage(
      id: imageId,
      projectId: projectId,
      ownerUid: sessionUid,
      kind: ProjectImageKind.uploaded,
      category: category,
      storagePath: path,
      mimeType: mime,
      sizeBytes: file.sizeBytes,
      width: 1280,
      height: 720,
      originalName: file.safeName,
      createdAt: DateTime(2026, 12, 9, 12),
      projectTitle: _projects[projectId]?.videoTitle,
      projectArchived: _projects[projectId]?.isArchived,
    );
    _images[imageId] = image;
    return image;
  }

  @override
  Future<ProjectImage> updateImageCategory({
    required String imageId,
    required ReferenceCategory category,
  }) async {
    _throwIfFailing(failNext);
    final image = _images[imageId];
    if (image == null || image.ownerUid != sessionUid || !image.isReference) {
      throw const ProjectFailure(
        ProjectFailureCode.notFound,
        'This image no longer exists.',
      );
    }
    final updated = image.copyWith(category: category);
    _images[imageId] = updated;
    return updated;
  }

  @override
  Future<void> deleteImage(String imageId) async {
    _throwIfFailing(failNext);
    final image = _images[imageId];
    if (image == null || image.ownerUid != sessionUid) {
      throw const ProjectFailure(
        ProjectFailureCode.notFound,
        'This image no longer exists.',
      );
    }
    _images.remove(imageId);
    removedStoragePaths.add(image.storagePath);
    if (image.isGenerated) {
      final project = _projects[image.projectId];
      if (project != null && project.coverImagePath == image.storagePath) {
        final replacements = _images.values
            .where(
              (item) => item.projectId == image.projectId && item.isGenerated,
            )
            .map((item) => item.storagePath)
            .toList();
        final replacement = replacements.isEmpty ? null : replacements.last;
        _projects[image.projectId] = project.copyWith(
          coverImagePath: replacement,
          clearCoverImagePath: replacement == null,
        );
      }
    }
  }

  @override
  Future<String> createSignedUrl(String storagePath) async {
    if (storagePath.trim().isEmpty) {
      throw const ProjectFailure(
        ProjectFailureCode.notFound,
        'This image is not available.',
      );
    }
    createdSignedPaths.add(storagePath);
    return 'https://storage.test/$storagePath';
  }
}

class FakeImagePickerService implements ImagePickerService {
  FakeImagePickerService({List<ReferenceFile> files = const []})
    : _files = List<ReferenceFile>.from(files);

  List<ReferenceFile> _files;
  int pickCalls = 0;
  Object? error;

  void queue(List<ReferenceFile> files) => _files = List.of(files);

  @override
  Future<List<ReferenceFile>> pickImages() async {
    pickCalls++;
    if (error != null) throw error!;
    return List<ReferenceFile>.from(_files);
  }
}

List<Override> testOverrides({
  required FakeAuthService auth,
  required FakeProfileService profile,
  FakeProjectRepository? projects,
  FakeImagePickerService? picker,
  String Function()? nextId,
  AppEnvironment? environment,
  List<Override> extraOverrides = const [],
}) {
  return [
    appEnvironmentProvider.overrideWithValue(environment ?? testEnvironment()),
    authServiceProvider.overrideWithValue(auth),
    profileServiceProvider.overrideWithValue(profile),
    projectRepositoryProvider.overrideWithValue(
      projects ?? FakeProjectRepository(),
    ),
    imagePickerServiceProvider.overrideWithValue(
      picker ?? FakeImagePickerService(),
    ),
    idGeneratorProvider.overrideWithValue(
      nextId ?? () => 'generated-${DateTime.now().microsecondsSinceEpoch}',
    ),
    ...extraOverrides,
  ];
}

Widget buildTestApp({
  required FakeAuthService auth,
  required FakeProfileService profile,
  FakeProjectRepository? projects,
  FakeImagePickerService? picker,
  String Function()? nextId,
  AppEnvironment? environment,
  List<Override> extraOverrides = const [],
}) {
  return ProviderScope(
    overrides: testOverrides(
      auth: auth,
      profile: profile,
      projects: projects,
      picker: picker,
      nextId: nextId,
      environment: environment,
      extraOverrides: extraOverrides,
    ),
    child: const StillCraftApp(),
  );
}
