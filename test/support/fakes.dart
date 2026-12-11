import 'dart:async';
import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod/misc.dart' show Override;
import 'package:stillcraft/app/stillcraft_app.dart';
import 'package:stillcraft/core/config/app_environment.dart';
import 'package:stillcraft/core/config/failures.dart';
import 'package:stillcraft/features/generation/application/generation_providers.dart';
import 'package:stillcraft/features/generation/application/image_export_service.dart';
import 'package:stillcraft/features/generation/data/generation_failures.dart';
import 'package:stillcraft/features/generation/data/generation_repository.dart';
import 'package:stillcraft/features/generation/domain/generation_job.dart';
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
  String? parentImageId,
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
    parentImageId: parentImageId,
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
          parentImageId: image.parentImageId,
        ),
      );
    }
    items.sort(
      (a, b) =>
          (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)),
    );
    return items;
  }

  @override
  Future<ProjectImage?> fetchImage(String imageId) async {
    _throwIfFailing(failNextFetch);
    final image = _images[imageId];
    if (image == null || image.ownerUid != sessionUid) return null;
    final project = _projects[image.projectId];
    return ProjectImage(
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
      parentImageId: image.parentImageId,
    );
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
            parentImageId: image.parentImageId,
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
    final copiedImageIds = <String, String>{};
    String? coverPath;
    for (final image in sourceImages) {
      final newId = _nextId();
      copiedImageIds[image.id] = newId;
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
        parentImageId: image.parentImageId == null
            ? null
            : copiedImageIds[image.parentImageId],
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

GenerationJob testGenerationJob({
  String id = 'job-1',
  String uid = 'firebase-uid-1',
  String projectId = 'project-1',
  GenerationJobType type = GenerationJobType.generate,
  GenerationJobStatus status = GenerationJobStatus.completed,
  String provider = 'siliconflow',
  String? textModel = 'nvidia/nemotron-3.5-super-vl',
  String? imageModel = 'Qwen/Qwen-Image',
  int requestedCount = 2,
  int completedCount = 2,
  int failedCount = 0,
  String? errorCode,
  String? errorMessage,
  bool cancelRequested = false,
  DateTime? createdAt,
  DateTime? updatedAt,
  DateTime? finishedAt,
  String projectTitle = 'How I edit in ten minutes',
}) {
  final created = createdAt ?? DateTime(2026, 12, 10, 10);
  return GenerationJob(
    id: id,
    ownerUid: uid,
    projectId: projectId,
    type: type,
    status: status,
    provider: provider,
    textModel: textModel,
    imageModel: imageModel,
    requestedCount: requestedCount,
    completedCount: completedCount,
    failedCount: failedCount,
    errorCode: errorCode,
    errorMessage: errorMessage,
    cancelRequested: cancelRequested,
    createdAt: created,
    updatedAt: updatedAt ?? created,
    finishedAt: finishedAt,
    projectTitle: projectTitle,
  );
}

GenerationOutput testGenerationOutput({
  String id = 'job-1-v1',
  String jobId = 'job-1',
  String projectId = 'project-1',
  int variationIndex = 1,
  GenerationOutputStatus status = GenerationOutputStatus.completed,
  String? imageId = 'image-generated-1',
  String? parentImageId,
  String instruction = '',
  String? maskPath,
  String? replacementPath,
  String provider = 'siliconflow',
  String? model = 'Qwen/Qwen-Image',
  String? errorCode,
  String? errorMessage,
  DateTime? createdAt,
  DateTime? finishedAt,
}) {
  return GenerationOutput(
    id: id,
    jobId: jobId,
    projectId: projectId,
    variationIndex: variationIndex,
    status: status,
    imageId: imageId,
    parentImageId: parentImageId,
    editInstruction: instruction,
    maskPath: maskPath,
    replacementPath: replacementPath,
    provider: provider,
    model: model,
    errorCode: errorCode,
    errorMessage: errorMessage,
    createdAt: createdAt ?? DateTime(2026, 12, 10, 10),
    finishedAt: finishedAt,
  );
}

ImageEdit testImageEdit({
  String id = 'job-1-edit',
  String uid = 'firebase-uid-1',
  String projectId = 'project-1',
  String parentImageId = 'image-generated-1',
  String? resultImageId = 'image-generated-2',
  String? jobId = 'job-1',
  String instruction = 'Replace the background with a stormy harbour.',
  String mode = 'whole_image',
  String? maskPath,
  String? replacementPath,
  String provider = 'siliconflow',
  String? model = 'Qwen/Qwen-Image-Edit-2509',
  String status = 'completed',
  String? errorCode,
  String? errorMessage,
  DateTime? keptAt,
  DateTime? createdAt,
  DateTime? completedAt,
}) {
  return ImageEdit(
    id: id,
    ownerUid: uid,
    projectId: projectId,
    parentImageId: parentImageId,
    resultImageId: resultImageId,
    jobId: jobId,
    instruction: instruction,
    mode: mode,
    maskPath: maskPath,
    replacementPath: replacementPath,
    provider: provider,
    model: model,
    status: status,
    errorCode: errorCode,
    errorMessage: errorMessage,
    keptAt: keptAt,
    createdAt: createdAt ?? DateTime(2026, 12, 10, 10),
    completedAt: completedAt,
  );
}

/// In-memory generation repository. It never calls a provider or Supabase.
class FakeGenerationRepository implements GenerationRepository {
  final Map<String, GenerationJob> jobs = {};
  final Map<String, List<GenerationOutput>> outputs = {};
  final Map<String, List<ImageEdit>> edits = {};
  final Map<String, StreamController<GenerationJobView>> _watchers = {};

  int startCalls = 0;
  int editCalls = 0;
  int retryCalls = 0;
  int startRequestedCount = 3;
  Completer<void>? editGate;
  final List<String?> retriedOutputIds = [];
  int cancelCalls = 0;
  int resumeCalls = 0;
  int keepCalls = 0;
  int uploadCalls = 0;

  GenerationFailure? failNext;
  GenerationJobView? nextStartView;
  GenerationJobView? nextEditView;

  final List<String> uploadedAssetPaths = [];
  final List<String> keptEditIds = [];

  void seedJob(GenerationJob job, {List<GenerationOutput>? outputs}) {
    jobs[job.id] = job;
    this.outputs[job.id] = List<GenerationOutput>.from(outputs ?? const []);
  }

  void seedEdit(ImageEdit edit) {
    edits.putIfAbsent(edit.projectId, () => []).add(edit);
  }

  GenerationJobView snapshot(String jobId) {
    final job = jobs[jobId]!;
    return GenerationJobView(
      job: job,
      outputs: List<GenerationOutput>.from(outputs[jobId] ?? const []),
      projectTitle: job.projectTitle,
    );
  }

  void emit(String jobId) {
    final controller = _watchers[jobId];
    if (controller == null || controller.isClosed) return;
    final view = snapshot(jobId);
    controller.add(view);
    if (view.job.isTerminal) {
      _watchers.remove(jobId);
      controller.close();
    }
  }

  void _throwIfFailing() {
    final failure = failNext;
    if (failure != null) {
      failNext = null;
      throw failure;
    }
  }

  @override
  Future<GenerationJobView> startGeneration({
    required String projectId,
    required String jobId,
    required String clientRequestId,
  }) async {
    startCalls++;
    _throwIfFailing();
    if (nextStartView != null) {
      final view = nextStartView!;
      nextStartView = null;
      seedJob(view.job, outputs: view.outputs);
      return view;
    }
    final job = testGenerationJob(
      id: jobId,
      projectId: projectId,
      status: GenerationJobStatus.queued,
      requestedCount: startRequestedCount,
      completedCount: 0,
    );
    seedJob(job);
    return snapshot(jobId);
  }

  @override
  Future<GenerationJobView> startEdit({
    required String projectId,
    required String jobId,
    required String clientRequestId,
    required String parentImageId,
    required String instruction,
    required String mode,
    String? maskPath,
    String? replacementPath,
  }) async {
    editCalls++;
    _throwIfFailing();
    final gate = editGate;
    if (gate != null) await gate.future;
    if (nextEditView != null) {
      final view = nextEditView!;
      nextEditView = null;
      seedJob(view.job, outputs: view.outputs);
      return view;
    }
    final output = testGenerationOutput(
      id: '$jobId-v1',
      jobId: jobId,
      projectId: projectId,
      status: GenerationOutputStatus.queued,
      imageId: null,
      parentImageId: parentImageId,
      instruction: instruction,
      maskPath: maskPath,
      replacementPath: replacementPath,
    );
    final job = testGenerationJob(
      id: jobId,
      projectId: projectId,
      type: GenerationJobType.edit,
      status: GenerationJobStatus.queued,
      requestedCount: 1,
      completedCount: 0,
    );
    seedJob(job, outputs: [output]);
    return snapshot(jobId);
  }

  @override
  Future<GenerationJobView> fetchJob(String jobId) async {
    if (!jobs.containsKey(jobId)) {
      throw const GenerationFailure(
        GenerationFailureCode.notFound,
        'This generation job no longer exists.',
      );
    }
    return snapshot(jobId);
  }

  @override
  Stream<GenerationJobView> watchJob(String jobId) {
    final controller = StreamController<GenerationJobView>(
      onListen: () => scheduleMicrotask(() => emit(jobId)),
    );
    _watchers[jobId] = controller;
    return controller.stream;
  }

  @override
  Future<List<GenerationJob>> fetchRecentJobs({int limit = 20}) async {
    final list = jobs.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list.take(limit).toList(growable: false);
  }

  @override
  Future<List<GenerationJob>> fetchProjectJobs(
    String projectId, {
    int limit = 10,
  }) async {
    final list = jobs.values.where((job) => job.projectId == projectId).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list.take(limit).toList(growable: false);
  }

  @override
  Future<GenerationJobView> resumeJob(String jobId) async {
    resumeCalls++;
    final job = jobs[jobId];
    if (job != null && !job.isTerminal) {
      jobs[jobId] = job.copyWith(status: GenerationJobStatus.generating);
      emit(jobId);
    }
    return snapshot(jobId);
  }

  @override
  Future<GenerationJobView> retryJob(String jobId, {String? outputId}) async {
    retryCalls++;
    retriedOutputIds.add(outputId);
    final job = jobs[jobId];
    if (job != null) {
      jobs[jobId] = job.copyWith(
        status: GenerationJobStatus.preparing,
        errorCode: '',
        errorMessage: '',
        cancelRequested: false,
      );
      emit(jobId);
    }
    return snapshot(jobId);
  }

  @override
  Future<GenerationJobView> cancelJob(String jobId) async {
    cancelCalls++;
    final job = jobs[jobId];
    if (job != null) {
      jobs[jobId] = job.copyWith(
        status: GenerationJobStatus.cancelled,
        errorCode: 'cancelled',
        errorMessage: 'Generation was cancelled.',
      );
      emit(jobId);
    }
    return snapshot(jobId);
  }

  @override
  Future<List<ImageEdit>> fetchEditHistory(
    String projectId, {
    int limit = 50,
  }) async {
    final list = List<ImageEdit>.from(edits[projectId] ?? const [])
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list.take(limit).toList(growable: false);
  }

  @override
  Future<GenerationOutput?> fetchOutputForImage(String imageId) async {
    for (final list in outputs.values) {
      for (final output in list) {
        if (output.imageId == imageId) return output;
      }
    }
    return null;
  }

  @override
  Future<void> keepEdit(String editId) async {
    keepCalls++;
    keptEditIds.add(editId);
    _throwIfFailing();
  }

  @override
  Future<String> uploadEditAsset({
    required String projectId,
    required String editId,
    required String kind,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    uploadCalls++;
    _throwIfFailing();
    final folder = kind == 'mask' ? 'masks' : 'replacements';
    final extension = mimeType == 'image/png' ? 'png' : 'jpg';
    final path =
        'firebase-uid-1/projects/$projectId/$folder/$editId.$extension';
    uploadedAssetPaths.add(path);
    return path;
  }
}

class FakeImageExportService implements ImageExportService {
  FakeImageExportService({Uint8List? bytes}) : bytes = bytes ?? _tinyPng;

  static final Uint8List _tinyPng = Uint8List.fromList(const [
    0x89,
    0x50,
    0x4E,
    0x47,
    0x0D,
    0x0A,
    0x1A,
    0x0A,
    0x00,
    0x00,
    0x00,
    0x0D,
    0x49,
    0x48,
    0x44,
    0x52,
    0x00,
    0x00,
    0x00,
    0x01,
    0x00,
    0x00,
    0x00,
    0x01,
    0x08,
    0x06,
    0x00,
    0x00,
    0x00,
    0x1F,
    0x15,
    0xC4,
    0x89,
    0x00,
    0x00,
    0x00,
    0x0D,
    0x49,
    0x44,
    0x41,
    0x54,
    0x78,
    0xDA,
    0x63,
    0xFC,
    0xCF,
    0xC0,
    0xF0,
    0x1F,
    0x00,
    0x05,
    0x00,
    0x01,
    0xFF,
    0x89,
    0x99,
    0x3D,
    0x1D,
    0x00,
    0x00,
    0x00,
    0x00,
    0x49,
    0x45,
    0x4E,
    0x44,
    0xAE,
    0x42,
    0x60,
    0x82,
  ]);

  final Uint8List bytes;
  int saveCalls = 0;
  int shareCalls = 0;
  int loadCalls = 0;
  String? lastPath;
  String? lastFileName;
  ExportFailure? failNext;

  void _throwIfFailing() {
    final failure = failNext;
    if (failure != null) {
      failNext = null;
      throw failure;
    }
  }

  @override
  Future<Uint8List> loadStorageImage(String storagePath) async {
    loadCalls++;
    lastPath = storagePath;
    _throwIfFailing();
    return bytes;
  }

  @override
  Future<Uint8List> loadUrl(String url) async {
    loadCalls++;
    _throwIfFailing();
    return bytes;
  }

  @override
  Future<void> saveToGallery({
    required Uint8List bytes,
    required String fileName,
  }) async {
    saveCalls++;
    lastFileName = fileName;
    _throwIfFailing();
  }

  @override
  Future<void> shareImage({
    required Uint8List bytes,
    required String fileName,
    Rect? sharePositionOrigin,
  }) async {
    shareCalls++;
    lastFileName = fileName;
    _throwIfFailing();
  }
}

List<Override> testOverrides({
  required FakeAuthService auth,
  required FakeProfileService profile,
  FakeProjectRepository? projects,
  FakeImagePickerService? picker,
  FakeGenerationRepository? generation,
  FakeImageExportService? export,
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
    generationRepositoryProvider.overrideWithValue(
      generation ?? FakeGenerationRepository(),
    ),
    imageExportServiceProvider.overrideWithValue(
      export ?? FakeImageExportService(),
    ),
    generationPollIntervalProvider.overrideWithValue(
      const Duration(milliseconds: 20),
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
  FakeGenerationRepository? generation,
  FakeImageExportService? export,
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
      generation: generation,
      export: export,
      nextId: nextId,
      environment: environment,
      extraOverrides: extraOverrides,
    ),
    child: const StillCraftApp(),
  );
}
