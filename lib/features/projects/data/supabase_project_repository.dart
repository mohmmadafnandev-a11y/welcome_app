import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show
        FileOptions,
        PostgrestException,
        StorageException,
        StorageFileApi,
        Supabase,
        SupabaseClient;
import 'package:uuid/uuid.dart';

import '../domain/project.dart';
import '../domain/project_details.dart';
import '../domain/project_image.dart';
import '../domain/project_input.dart';
import '../domain/project_preferences.dart';
import '../domain/project_validation.dart';
import '../domain/reference_file.dart';
import 'project_failures.dart';
import 'project_repository.dart';

/// Supabase implementation of project persistence and private media storage.
///
/// Authorization is never derived from method arguments: every query uses the
/// current Firebase UID, and Supabase RLS independently checks the JWT `sub`.
class SupabaseProjectRepository implements ProjectRepository {
  SupabaseProjectRepository({
    SupabaseClient? client,
    String Function()? currentUid,
    DateTime Function()? now,
    String Function()? idGenerator,
  }) : _client = client ?? Supabase.instance.client,
       _currentUid = currentUid ?? _firebaseUid,
       _now = now ?? DateTime.now,
       _idGenerator = idGenerator ?? const Uuid().v4;

  static const String bucket = 'project-media';
  static const int signedUrlSeconds = 60 * 60;

  final SupabaseClient _client;
  final String Function() _currentUid;
  final DateTime Function() _now;
  final String Function() _idGenerator;
  final Map<String, _CachedSignedUrl> _signedUrls = {};

  StorageFileApi get _storage => _client.storage.from(bucket);

  static String _firebaseUid() => FirebaseAuth.instance.currentUser?.uid ?? '';

  String _requireUid() {
    final uid = _currentUid().trim();
    if (uid.isEmpty) {
      throw const ProjectFailure(
        ProjectFailureCode.unauthorized,
        'Your session has expired. Sign in again.',
      );
    }
    return uid;
  }

  void _validateId(String value, String label) {
    if (!RegExp(r'^[A-Za-z0-9_-]{1,100}$').hasMatch(value)) {
      throw ProjectFailure(
        ProjectFailureCode.validation,
        'The $label identifier is invalid.',
      );
    }
  }

  @override
  Future<List<Project>> fetchActiveProjects() =>
      _fetchProjects(archived: false);

  @override
  Future<List<Project>> fetchArchivedProjects() =>
      _fetchProjects(archived: true);

  Future<List<Project>> _fetchProjects({required bool archived}) async {
    final uid = _requireUid();
    try {
      var query = _client.from('projects').select().eq('firebase_uid', uid);
      query = archived
          ? query.not('archived_at', 'is', null)
          : query.isFilter('archived_at', null);
      final rows = await query.order('created_at', ascending: false);
      return rows
          .map((row) => Project.fromMap(Map<String, dynamic>.from(row)))
          .toList(growable: false);
    } on PostgrestException catch (error) {
      throw _mapPostgrest(error);
    } catch (error) {
      throw _mapUnexpected(error);
    }
  }

  @override
  Future<Project?> fetchProject(String projectId) async {
    _validateId(projectId, 'project');
    final uid = _requireUid();
    try {
      final row = await _client
          .from('projects')
          .select()
          .eq('id', projectId)
          .eq('firebase_uid', uid)
          .maybeSingle();
      if (row == null) return null;
      return Project.fromMap(Map<String, dynamic>.from(row));
    } on PostgrestException catch (error) {
      throw _mapPostgrest(error);
    } catch (error) {
      throw _mapUnexpected(error);
    }
  }

  @override
  Future<ProjectDetails?> fetchProjectDetails(String projectId) async {
    final project = await fetchProject(projectId);
    if (project == null) return null;
    final images = await _fetchProjectImages(projectId, project);
    return ProjectDetails(project: project, images: images);
  }

  Future<List<ProjectImage>> _fetchProjectImages(
    String projectId,
    Project project,
  ) async {
    final uid = _requireUid();
    try {
      final rows = await _client
          .from('project_images')
          .select()
          .eq('project_id', projectId)
          .eq('firebase_uid', uid)
          .order('created_at', ascending: true);
      return rows
          .map(
            (row) => ProjectImage.fromMap(
              Map<String, dynamic>.from(row),
              projectTitle: project.videoTitle,
              projectArchived: project.isArchived,
            ),
          )
          .toList(growable: false);
    } on PostgrestException catch (error) {
      throw _mapPostgrest(error);
    } catch (error) {
      throw _mapUnexpected(error);
    }
  }

  @override
  Future<List<ProjectImage>> fetchGalleryImages(ProjectImageKind kind) async {
    final uid = _requireUid();
    try {
      final rows = await _client
          .from('project_images')
          .select(
            'id, project_id, firebase_uid, kind, category, storage_path, '
            'mime_type, size_bytes, width, height, original_name, created_at, '
            'parent_image_id, '
            'project:projects(id, video_title, archived_at)',
          )
          .eq('firebase_uid', uid)
          .eq('kind', kind.storageValue)
          .order('created_at', ascending: false);
      return rows
          .map((row) => ProjectImage.fromMap(Map<String, dynamic>.from(row)))
          .toList(growable: false);
    } on PostgrestException catch (error) {
      throw _mapPostgrest(error);
    } catch (error) {
      throw _mapUnexpected(error);
    }
  }

  @override
  Future<ProjectImage?> fetchImage(String imageId) async {
    _validateId(imageId, 'image');
    final uid = _requireUid();
    try {
      final row = await _client
          .from('project_images')
          .select(
            'id, project_id, firebase_uid, kind, category, storage_path, '
            'mime_type, size_bytes, width, height, original_name, created_at, '
            'parent_image_id, '
            'project:projects(id, video_title, archived_at)',
          )
          .eq('id', imageId)
          .eq('firebase_uid', uid)
          .maybeSingle();
      if (row == null) return null;
      return ProjectImage.fromMap(Map<String, dynamic>.from(row));
    } on PostgrestException catch (error) {
      throw _mapPostgrest(error);
    } catch (error) {
      throw _mapUnexpected(error);
    }
  }

  @override
  Future<Project> createProject({
    required String projectId,
    required ProjectInput input,
  }) async {
    _validateId(projectId, 'project');
    final uid = _requireUid();
    try {
      final row = await _client
          .from('projects')
          .upsert({
            'id': projectId,
            'firebase_uid': uid,
            ...input.toMap(),
            'status': 'draft',
            'updated_at': _now().toUtc().toIso8601String(),
          }, onConflict: 'id')
          .select()
          .single();
      return Project.fromMap(Map<String, dynamic>.from(row));
    } on PostgrestException catch (error) {
      throw _mapPostgrest(error);
    } catch (error) {
      throw _mapUnexpected(error);
    }
  }

  @override
  Future<Project> updateProject({
    required String projectId,
    required ProjectInput input,
  }) async {
    _validateId(projectId, 'project');
    final uid = _requireUid();
    try {
      final row = await _client
          .from('projects')
          .update({
            ...input.toMap(),
            'updated_at': _now().toUtc().toIso8601String(),
          })
          .eq('id', projectId)
          .eq('firebase_uid', uid)
          .select()
          .maybeSingle();
      if (row == null) {
        throw const ProjectFailure(
          ProjectFailureCode.notFound,
          'This project no longer exists.',
        );
      }
      return Project.fromMap(Map<String, dynamic>.from(row));
    } on PostgrestException catch (error) {
      throw _mapPostgrest(error);
    } catch (error) {
      throw _mapUnexpected(error);
    }
  }

  @override
  Future<Project> duplicateProject({
    required String projectId,
    required String newProjectId,
    required String title,
  }) async {
    _validateId(projectId, 'project');
    _validateId(newProjectId, 'project');
    final uid = _requireUid();
    final source = await fetchProject(projectId);
    if (source == null) {
      throw const ProjectFailure(
        ProjectFailureCode.notFound,
        'This project no longer exists.',
      );
    }

    final sourceImages = await _fetchProjectImages(projectId, source);
    final copiedPaths = <String>[];
    final copiedImageIds = <String, String>{};
    String? copiedCoverPath;
    var projectCreated = false;

    try {
      final cleanTitle = title.trim();
      final duplicateTitle = cleanTitle.isNotEmpty
          ? cleanTitle
          : '${source.displayTitle} (Copy)';

      final projectRow = await _client
          .from('projects')
          .insert({
            'id': newProjectId,
            'firebase_uid': uid,
            'video_title': duplicateTitle,
            'video_description': source.videoDescription,
            'keywords': source.keywords,
            'thumbnail_description': source.thumbnailDescription,
            'style': source.style.storageValue,
            'aspect_ratio': source.aspectRatio.storageValue,
            'image_quantity': source.imageQuantity,
            'status': source.status,
            'updated_at': _now().toUtc().toIso8601String(),
          })
          .select()
          .single();
      projectCreated = true;

      for (final image in sourceImages) {
        final newImageId = _idGenerator();
        final extension = _extensionFor(image.storagePath);
        final newPath = image.isGenerated
            ? buildGeneratedStoragePath(
                uid: uid,
                projectId: newProjectId,
                imageId: newImageId,
                extension: extension,
              )
            : buildReferenceStoragePath(
                uid: uid,
                projectId: newProjectId,
                imageId: newImageId,
                extension: extension,
              );
        await _storage.copy(image.storagePath, newPath);
        copiedPaths.add(newPath);
        copiedImageIds[image.id] = newImageId;
        await _client.from('project_images').insert({
          'id': newImageId,
          'project_id': newProjectId,
          'firebase_uid': uid,
          'kind': image.kind.storageValue,
          'category': image.category?.storageValue,
          'storage_path': newPath,
          'mime_type': image.mimeType,
          'size_bytes': image.sizeBytes,
          'width': image.width,
          'height': image.height,
          'original_name': image.originalName,
          'parent_image_id': copiedImageIds[image.parentImageId],
        });
        if (image.storagePath == source.coverImagePath) {
          copiedCoverPath = newPath;
        }
      }

      if (copiedCoverPath != null) {
        final updated = await _client
            .from('projects')
            .update({'cover_image_path': copiedCoverPath})
            .eq('id', newProjectId)
            .eq('firebase_uid', uid)
            .select()
            .single();
        return Project.fromMap(Map<String, dynamic>.from(updated));
      }
      return Project.fromMap(Map<String, dynamic>.from(projectRow));
    } catch (error) {
      await _cleanupDuplicate(
        projectId: newProjectId,
        copiedPaths: copiedPaths,
        projectCreated: projectCreated,
      );
      if (error is ProjectFailure) rethrow;
      if (error is PostgrestException) throw _mapPostgrest(error);
      if (error is StorageException) throw _mapStorage(error);
      throw _mapUnexpected(error);
    }
  }

  Future<void> _cleanupDuplicate({
    required String projectId,
    required List<String> copiedPaths,
    required bool projectCreated,
  }) async {
    if (copiedPaths.isNotEmpty) {
      try {
        await _storage.remove(copiedPaths);
      } catch (_) {
        // Best effort: the database rollback below is the priority.
      }
    }
    if (projectCreated) {
      try {
        await _client.from('projects').delete().eq('id', projectId);
      } catch (_) {
        // Best effort. A leftover empty project is visible and deletable.
      }
    }
  }

  @override
  Future<void> archiveProject(String projectId) =>
      _setArchived(projectId, archived: true);

  @override
  Future<void> unarchiveProject(String projectId) =>
      _setArchived(projectId, archived: false);

  Future<void> _setArchived(String projectId, {required bool archived}) async {
    _validateId(projectId, 'project');
    final uid = _requireUid();
    try {
      final now = _now().toUtc().toIso8601String();
      final updated = await _client
          .from('projects')
          .update({'archived_at': archived ? now : null, 'updated_at': now})
          .eq('id', projectId)
          .eq('firebase_uid', uid)
          .select('id');
      if (updated.isEmpty) {
        throw const ProjectFailure(
          ProjectFailureCode.notFound,
          'This project no longer exists.',
        );
      }
    } on PostgrestException catch (error) {
      throw _mapPostgrest(error);
    } catch (error) {
      throw _mapUnexpected(error);
    }
  }

  @override
  Future<void> deleteProject(String projectId) async {
    _validateId(projectId, 'project');
    final uid = _requireUid();
    try {
      final images = await _client
          .from('project_images')
          .select('storage_path')
          .eq('project_id', projectId)
          .eq('firebase_uid', uid);
      final paths = images
          .map((row) => row['storage_path']?.toString() ?? '')
          .where((path) => path.isNotEmpty)
          .toList(growable: false);

      final deleted = await _client
          .from('projects')
          .delete()
          .eq('id', projectId)
          .eq('firebase_uid', uid)
          .select('id');
      if (deleted.isEmpty) {
        throw const ProjectFailure(
          ProjectFailureCode.notFound,
          'This project no longer exists.',
        );
      }

      if (paths.isNotEmpty) {
        try {
          await _storage.remove(paths);
        } catch (_) {
          // Rows are gone. The files stay private to this user; a later
          // maintenance job can reclaim them. No other account can read them.
        }
      }
    } on PostgrestException catch (error) {
      throw _mapPostgrest(error);
    } catch (error) {
      throw _mapUnexpected(error);
    }
  }

  @override
  Future<ProjectImage> uploadReference({
    required String projectId,
    required String imageId,
    required ReferenceFile file,
    required ReferenceCategory category,
  }) async {
    _validateId(projectId, 'project');
    _validateId(imageId, 'image');
    final uid = _requireUid();
    final validation = validateReferenceFile(file);
    if (validation != null) {
      throw ProjectFailure(ProjectFailureCode.validation, validation);
    }

    final mime = canonicalReferenceMimeType(
      mimeType: file.mimeType,
      name: file.name,
    );
    final path = buildReferenceStoragePath(
      uid: uid,
      projectId: projectId,
      imageId: imageId,
      extension: referenceExtension(mimeType: mime, name: file.name),
    );

    final Uint8List bytes;
    try {
      bytes = await file.readBytes();
    } catch (_) {
      throw const ProjectFailure(
        ProjectFailureCode.storage,
        'The selected image could not be read. Choose it again.',
      );
    }
    if (!appearsToBeImageBytes(bytes)) {
      throw ProjectFailure(
        ProjectFailureCode.validation,
        '${file.safeName} is not a readable image file.',
      );
    }

    final dimensions = await _readDimensions(bytes);

    try {
      await _storage.uploadBinary(
        path,
        bytes,
        fileOptions: FileOptions(
          contentType: mime,
          cacheControl: '3600',
          upsert: true,
        ),
      );
    } on StorageException catch (error) {
      throw _mapStorage(error);
    } catch (error) {
      throw _mapUnexpected(error);
    }

    try {
      final row = await _client
          .from('project_images')
          .upsert({
            'id': imageId,
            'project_id': projectId,
            'firebase_uid': uid,
            'kind': ProjectImageKind.uploaded.storageValue,
            'category': category.storageValue,
            'storage_path': path,
            'mime_type': mime,
            'size_bytes': file.sizeBytes,
            'width': dimensions.$1,
            'height': dimensions.$2,
            'original_name': file.safeName,
          }, onConflict: 'id')
          .select()
          .single();
      return ProjectImage.fromMap(Map<String, dynamic>.from(row));
    } catch (error) {
      await _removeIfRowMissing(imageId, uid, path);
      if (error is PostgrestException) throw _mapPostgrest(error);
      throw _mapUnexpected(error);
    }
  }

  Future<void> _removeIfRowMissing(
    String imageId,
    String uid,
    String path,
  ) async {
    try {
      final existing = await _client
          .from('project_images')
          .select('id')
          .eq('id', imageId)
          .eq('firebase_uid', uid)
          .maybeSingle();
      if (existing == null) await _storage.remove([path]);
    } catch (_) {
      // The user can retry; the object remains in their private folder.
    }
  }

  Future<(int?, int?)> _readDimensions(Uint8List bytes) async {
    try {
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      final width = descriptor.width;
      final height = descriptor.height;
      descriptor.dispose();
      buffer.dispose();
      return (width, height);
    } catch (_) {
      return (null, null);
    }
  }

  @override
  Future<ProjectImage> updateImageCategory({
    required String imageId,
    required ReferenceCategory category,
  }) async {
    _validateId(imageId, 'image');
    final uid = _requireUid();
    try {
      final row = await _client
          .from('project_images')
          .update({'category': category.storageValue})
          .eq('id', imageId)
          .eq('firebase_uid', uid)
          .eq('kind', ProjectImageKind.uploaded.storageValue)
          .select()
          .maybeSingle();
      if (row == null) {
        throw const ProjectFailure(
          ProjectFailureCode.notFound,
          'This image no longer exists.',
        );
      }
      return ProjectImage.fromMap(Map<String, dynamic>.from(row));
    } on PostgrestException catch (error) {
      throw _mapPostgrest(error);
    } catch (error) {
      throw _mapUnexpected(error);
    }
  }

  @override
  Future<void> deleteImage(String imageId) async {
    _validateId(imageId, 'image');
    final uid = _requireUid();
    try {
      final row = await _client
          .from('project_images')
          .select()
          .eq('id', imageId)
          .eq('firebase_uid', uid)
          .maybeSingle();
      if (row == null) {
        throw const ProjectFailure(
          ProjectFailureCode.notFound,
          'This image no longer exists.',
        );
      }
      final image = ProjectImage.fromMap(Map<String, dynamic>.from(row));

      final deleted = await _client
          .from('project_images')
          .delete()
          .eq('id', imageId)
          .eq('firebase_uid', uid)
          .select('id');
      if (deleted.isEmpty) {
        throw const ProjectFailure(
          ProjectFailureCode.notFound,
          'This image no longer exists.',
        );
      }

      if (image.isGenerated) {
        await _repairProjectCover(image);
      }
      try {
        await _storage.remove([image.storagePath]);
      } catch (_) {
        // Metadata is gone and the object stays private to this user.
      }
    } on PostgrestException catch (error) {
      throw _mapPostgrest(error);
    } catch (error) {
      throw _mapUnexpected(error);
    }
  }

  Future<void> _repairProjectCover(ProjectImage image) async {
    try {
      final project = await _client
          .from('projects')
          .select('id, cover_image_path')
          .eq('id', image.projectId)
          .eq('firebase_uid', image.ownerUid)
          .maybeSingle();
      if (project == null) return;
      if (project['cover_image_path'] != image.storagePath) return;

      final replacement = await _client
          .from('project_images')
          .select('storage_path')
          .eq('project_id', image.projectId)
          .eq('kind', ProjectImageKind.generated.storageValue)
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();
      await _client
          .from('projects')
          .update({'cover_image_path': replacement?['storage_path']})
          .eq('id', image.projectId)
          .eq('firebase_uid', image.ownerUid);
    } catch (_) {
      // Cover repair is best effort; details derives a preview from generated
      // images when the cover path is missing.
    }
  }

  @override
  Future<String> createSignedUrl(String storagePath) async {
    final trimmed = storagePath.trim();
    if (trimmed.isEmpty) {
      throw const ProjectFailure(
        ProjectFailureCode.notFound,
        'This image is not available.',
      );
    }
    final cached = _signedUrls[trimmed];
    final now = _now();
    if (cached != null && cached.expiresAt.isAfter(now)) {
      return cached.url;
    }
    try {
      final url = await _storage.createSignedUrl(trimmed, signedUrlSeconds);
      _signedUrls[trimmed] = _CachedSignedUrl(
        url,
        now.add(const Duration(seconds: signedUrlSeconds - 90)),
      );
      return url;
    } on StorageException catch (error) {
      throw _mapStorage(error);
    } catch (error) {
      throw _mapUnexpected(error);
    }
  }

  static String buildReferenceStoragePath({
    required String uid,
    required String projectId,
    required String imageId,
    required String extension,
  }) {
    return '$uid/projects/$projectId/references/$imageId.$extension';
  }

  static String buildGeneratedStoragePath({
    required String uid,
    required String projectId,
    required String imageId,
    required String extension,
  }) {
    return '$uid/projects/$projectId/generated/$imageId.$extension';
  }

  static String _extensionFor(String storagePath) {
    final name = storagePath.split('/').last;
    final dot = name.lastIndexOf('.');
    if (dot <= 0 || dot == name.length - 1) return 'jpg';
    return name.substring(dot + 1).toLowerCase();
  }

  static ProjectFailure _mapPostgrest(PostgrestException error) {
    switch (error.code) {
      case '42501':
      case 'PGRST301':
        return const ProjectFailure(
          ProjectFailureCode.unauthorized,
          'You do not have access to this project.',
        );
      case 'PGRST116':
        return const ProjectFailure(
          ProjectFailureCode.notFound,
          'This item no longer exists.',
        );
      case '23505':
        return const ProjectFailure(
          ProjectFailureCode.conflict,
          'This item already exists. Refresh and try again.',
        );
      case '23503':
      case '22P02':
      case '23514':
        return const ProjectFailure(
          ProjectFailureCode.validation,
          'Some project details are invalid. Check the form and try again.',
        );
    }
    final message = error.message.toLowerCase();
    if (message.contains('jwt') || message.contains('permission')) {
      return const ProjectFailure(
        ProjectFailureCode.unauthorized,
        'Your session has expired. Sign in again.',
      );
    }
    if (message.contains('fetch') || message.contains('network')) {
      return const ProjectFailure(
        ProjectFailureCode.network,
        'No connection. Check your network and try again.',
      );
    }
    return const ProjectFailure(
      ProjectFailureCode.unknown,
      'We could not save your project. Please try again.',
    );
  }

  static ProjectFailure _mapStorage(StorageException error) {
    switch (error.statusCode) {
      case '404':
      case '400':
        return const ProjectFailure(
          ProjectFailureCode.notFound,
          'This image is no longer available.',
        );
      case '403':
        return const ProjectFailure(
          ProjectFailureCode.unauthorized,
          'You do not have access to this image.',
        );
      case '413':
        return const ProjectFailure(
          ProjectFailureCode.validation,
          'The image is too large for storage.',
        );
    }
    return const ProjectFailure(
      ProjectFailureCode.storage,
      'The image could not be uploaded. Check your connection and retry.',
    );
  }

  static ProjectFailure _mapUnexpected(Object error) {
    if (error is ProjectFailure) return error;
    if (error is PostgrestException) return _mapPostgrest(error);
    if (error is StorageException) return _mapStorage(error);
    final message = error.toString().toLowerCase();
    if (message.contains('socket') || message.contains('network')) {
      return const ProjectFailure(
        ProjectFailureCode.network,
        'No connection. Check your network and try again.',
      );
    }
    return const ProjectFailure(
      ProjectFailureCode.unknown,
      'Something went wrong. Check your connection and try again.',
    );
  }
}

class _CachedSignedUrl {
  const _CachedSignedUrl(this.url, this.expiresAt);

  final String url;
  final DateTime expiresAt;
}
