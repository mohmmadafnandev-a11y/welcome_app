import 'dart:async';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:functions_client/functions_client.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show
        FileOptions,
        PostgresChangeEvent,
        PostgresChangeFilter,
        PostgresChangeFilterType,
        PostgrestException,
        RealtimeChannel,
        StorageException,
        Supabase,
        SupabaseClient;

import '../domain/generation_job.dart';
import 'generation_failures.dart';

/// Persistence boundary for durable generation jobs and edit history.
///
/// Job creation and every state transition happen inside the authenticated
/// `generation-worker` Edge Function. This client can read its own rows and ask
/// the function to start, resume, retry, cancel or keep an edit.
abstract class GenerationRepository {
  Future<GenerationJobView> startGeneration({
    required String projectId,
    required String jobId,
    required String clientRequestId,
  });

  Future<GenerationJobView> startEdit({
    required String projectId,
    required String jobId,
    required String clientRequestId,
    required String parentImageId,
    required String instruction,
    required String mode,
    String? maskPath,
    String? replacementPath,
  });

  Future<GenerationJobView> fetchJob(String jobId);

  /// Emits job updates until terminal. Implementations may use Realtime and
  /// must keep polling as a fallback.
  Stream<GenerationJobView> watchJob(String jobId);

  Future<List<GenerationJob>> fetchRecentJobs({int limit = 20});

  Future<List<GenerationJob>> fetchProjectJobs(
    String projectId, {
    int limit = 10,
  });

  Future<GenerationJobView> resumeJob(String jobId);

  Future<GenerationJobView> retryJob(String jobId, {String? outputId});

  Future<GenerationJobView> cancelJob(String jobId);

  Future<List<ImageEdit>> fetchEditHistory(String projectId, {int limit = 50});

  Future<GenerationOutput?> fetchOutputForImage(String imageId);

  Future<void> keepEdit(String editId);

  /// Stores a mask or replacement image in the owner's private project folder.
  Future<String> uploadEditAsset({
    required String projectId,
    required String editId,
    required String kind,
    required Uint8List bytes,
    required String mimeType,
  });
}

class SupabaseGenerationRepository implements GenerationRepository {
  SupabaseGenerationRepository({
    SupabaseClient? client,
    String Function()? currentUid,
    this.pollInterval = const Duration(seconds: 3),
  }) : _client = client ?? Supabase.instance.client,
       _currentUid = currentUid ?? _firebaseUid;

  static const String functionName = 'generation-worker';
  static const String bucket = 'project-media';

  final SupabaseClient _client;
  final String Function() _currentUid;
  final Duration pollInterval;

  static String _firebaseUid() => FirebaseAuth.instance.currentUser?.uid ?? '';

  String _requireUid() {
    final uid = _currentUid().trim();
    if (uid.isEmpty) {
      throw const GenerationFailure(
        GenerationFailureCode.unauthorized,
        'Your session has expired. Sign in again.',
      );
    }
    return uid;
  }

  void _validateId(String value, String label) {
    if (!RegExp(r'^[A-Za-z0-9_-]{1,100}$').hasMatch(value)) {
      throw GenerationFailure(
        GenerationFailureCode.validation,
        'The $label identifier is invalid.',
      );
    }
  }

  Future<Map<String, dynamic>> _invoke(Map<String, dynamic> body) async {
    try {
      final response = await _client.functions.invoke(functionName, body: body);
      final data = response.data;
      if (data is Map) return Map<String, dynamic>.from(data);
      throw const GenerationFailure(
        GenerationFailureCode.unknown,
        'The generation service returned an unreadable response.',
      );
    } on FunctionException catch (error) {
      throw GenerationFailure.fromFunction(error);
    } on GenerationFailure {
      rethrow;
    } catch (error) {
      final message = error.toString().toLowerCase();
      if (message.contains('socket') || message.contains('network')) {
        throw const GenerationFailure(
          GenerationFailureCode.network,
          'No connection to the generation service. Check your network and retry.',
        );
      }
      throw const GenerationFailure(
        GenerationFailureCode.unknown,
        'Generation could not be completed. Please try again.',
      );
    }
  }

  GenerationJobView _view(Map<String, dynamic> data) {
    return GenerationJobView.fromResponse(data);
  }

  @override
  Future<GenerationJobView> startGeneration({
    required String projectId,
    required String jobId,
    required String clientRequestId,
  }) async {
    _validateId(projectId, 'project');
    _validateId(jobId, 'job');
    _validateId(clientRequestId, 'request');
    _requireUid();
    final data = await _invoke({
      'action': 'start',
      'projectId': projectId,
      'jobId': jobId,
      'clientRequestId': clientRequestId,
    });
    return _view(data);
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
    _validateId(projectId, 'project');
    _validateId(jobId, 'job');
    _validateId(clientRequestId, 'request');
    _validateId(parentImageId, 'image');
    final clean = instruction.trim();
    if (clean.length < 5 || clean.length > 500) {
      throw const GenerationFailure(
        GenerationFailureCode.validation,
        'Describe the change in 5 to 500 characters.',
      );
    }
    _requireUid();
    final data = await _invoke({
      'action': 'edit',
      'projectId': projectId,
      'jobId': jobId,
      'clientRequestId': clientRequestId,
      'parentImageId': parentImageId,
      'instruction': clean,
      'mode': mode,
      'maskPath': ?maskPath,
      'replacementPath': ?replacementPath,
    });
    return _view(data);
  }

  @override
  Future<GenerationJobView> fetchJob(String jobId) async {
    _validateId(jobId, 'job');
    final uid = _requireUid();
    try {
      final row = await _client
          .from('generation_jobs')
          .select('*, project:projects(video_title)')
          .eq('id', jobId)
          .eq('firebase_uid', uid)
          .maybeSingle();
      if (row == null) {
        throw const GenerationFailure(
          GenerationFailureCode.notFound,
          'This generation job no longer exists.',
        );
      }
      final outputs = await _client
          .from('generation_outputs')
          .select()
          .eq('job_id', jobId)
          .eq('firebase_uid', uid)
          .order('variation_index', ascending: true);
      final job = GenerationJob.fromMap(Map<String, dynamic>.from(row));
      return GenerationJobView(
        job: job,
        outputs: outputs
            .map(
              (output) =>
                  GenerationOutput.fromMap(Map<String, dynamic>.from(output)),
            )
            .toList(growable: false),
        projectTitle: job.projectTitle,
      );
    } on PostgrestException catch (error) {
      throw _mapPostgrest(error);
    } on GenerationFailure {
      rethrow;
    } catch (error) {
      throw _mapUnexpected(error);
    }
  }

  @override
  Stream<GenerationJobView> watchJob(String jobId) {
    _validateId(jobId, 'job');
    final uid = _requireUid();
    late StreamController<GenerationJobView> controller;
    Timer? timer;
    RealtimeChannel? channel;
    var closed = false;
    var busy = false;
    String? fingerprint;

    Future<void> close() async {
      if (closed) return;
      closed = true;
      timer?.cancel();
      final current = channel;
      channel = null;
      if (current != null) {
        try {
          await _client.removeChannel(current);
        } catch (_) {
          // Polling has already stopped; a leaked channel is harmless.
        }
      }
      if (!controller.isClosed) await controller.close();
    }

    Future<void> refresh() async {
      if (closed || busy) return;
      busy = true;
      try {
        final view = await fetchJob(jobId);
        if (closed) return;
        final next =
            '${view.job.status.storageValue}|${view.job.completedCount}|'
            '${view.job.failedCount}|'
            '${view.outputs.map((o) => '${o.id}:${o.status.storageValue}').join(',')}';
        if (next != fingerprint) {
          fingerprint = next;
          controller.add(view);
        }
        if (view.job.isTerminal) {
          await close();
          return;
        }
        timer ??= Timer.periodic(pollInterval, (_) => refresh());
      } catch (error, stackTrace) {
        if (!closed) {
          controller.addError(error, stackTrace);
          timer ??= Timer.periodic(pollInterval, (_) => refresh());
        }
      } finally {
        busy = false;
      }
    }

    controller = StreamController<GenerationJobView>(
      onListen: () {
        refresh();
        try {
          channel = _client
              .channel('stillcraft-job-$jobId-$uid')
              .onPostgresChanges(
                event: PostgresChangeEvent.all,
                schema: 'public',
                table: 'generation_jobs',
                filter: PostgresChangeFilter(
                  type: PostgresChangeFilterType.eq,
                  column: 'id',
                  value: jobId,
                ),
                callback: (_) => refresh(),
              )
              .onPostgresChanges(
                event: PostgresChangeEvent.all,
                schema: 'public',
                table: 'generation_outputs',
                filter: PostgresChangeFilter(
                  type: PostgresChangeFilterType.eq,
                  column: 'job_id',
                  value: jobId,
                ),
                callback: (_) => refresh(),
              )
              .subscribe();
        } catch (_) {
          // Polling remains the reliable transport.
          channel = null;
        }
      },
      onCancel: () {
        unawaited(close());
      },
    );
    return controller.stream;
  }

  @override
  Future<List<GenerationJob>> fetchRecentJobs({int limit = 20}) async {
    final uid = _requireUid();
    try {
      final rows = await _client
          .from('generation_jobs')
          .select('*, project:projects(video_title)')
          .eq('firebase_uid', uid)
          .order('created_at', ascending: false)
          .limit(limit);
      return rows
          .map((row) => GenerationJob.fromMap(Map<String, dynamic>.from(row)))
          .toList(growable: false);
    } on PostgrestException catch (error) {
      throw _mapPostgrest(error);
    } catch (error) {
      throw _mapUnexpected(error);
    }
  }

  @override
  Future<List<GenerationJob>> fetchProjectJobs(
    String projectId, {
    int limit = 10,
  }) async {
    _validateId(projectId, 'project');
    final uid = _requireUid();
    try {
      final rows = await _client
          .from('generation_jobs')
          .select('*, project:projects(video_title)')
          .eq('project_id', projectId)
          .eq('firebase_uid', uid)
          .order('created_at', ascending: false)
          .limit(limit);
      return rows
          .map((row) => GenerationJob.fromMap(Map<String, dynamic>.from(row)))
          .toList(growable: false);
    } on PostgrestException catch (error) {
      throw _mapPostgrest(error);
    } catch (error) {
      throw _mapUnexpected(error);
    }
  }

  @override
  Future<GenerationJobView> resumeJob(String jobId) async {
    _validateId(jobId, 'job');
    _requireUid();
    return _view(await _invoke({'action': 'resume', 'jobId': jobId}));
  }

  @override
  Future<GenerationJobView> retryJob(String jobId, {String? outputId}) async {
    _validateId(jobId, 'job');
    if (outputId != null) _validateId(outputId, 'output');
    _requireUid();
    return _view(
      await _invoke({'action': 'retry', 'jobId': jobId, 'outputId': ?outputId}),
    );
  }

  @override
  Future<GenerationJobView> cancelJob(String jobId) async {
    _validateId(jobId, 'job');
    _requireUid();
    return _view(await _invoke({'action': 'cancel', 'jobId': jobId}));
  }

  @override
  Future<List<ImageEdit>> fetchEditHistory(
    String projectId, {
    int limit = 50,
  }) async {
    _validateId(projectId, 'project');
    final uid = _requireUid();
    try {
      final rows = await _client
          .from('image_edits')
          .select()
          .eq('project_id', projectId)
          .eq('firebase_uid', uid)
          .order('created_at', ascending: false)
          .limit(limit);
      return rows
          .map((row) => ImageEdit.fromMap(Map<String, dynamic>.from(row)))
          .toList(growable: false);
    } on PostgrestException catch (error) {
      throw _mapPostgrest(error);
    } catch (error) {
      throw _mapUnexpected(error);
    }
  }

  @override
  Future<GenerationOutput?> fetchOutputForImage(String imageId) async {
    _validateId(imageId, 'image');
    final uid = _requireUid();
    try {
      final row = await _client
          .from('generation_outputs')
          .select()
          .eq('image_id', imageId)
          .eq('firebase_uid', uid)
          .maybeSingle();
      if (row == null) return null;
      return GenerationOutput.fromMap(Map<String, dynamic>.from(row));
    } on PostgrestException catch (error) {
      throw _mapPostgrest(error);
    } catch (error) {
      throw _mapUnexpected(error);
    }
  }

  @override
  Future<void> keepEdit(String editId) async {
    _validateId(editId, 'edit');
    _requireUid();
    await _invoke({'action': 'keep-edit', 'editId': editId});
  }

  @override
  Future<String> uploadEditAsset({
    required String projectId,
    required String editId,
    required String kind,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    _validateId(projectId, 'project');
    _validateId(editId, 'edit');
    final uid = _requireUid();
    if (bytes.isEmpty) {
      throw const GenerationFailure(
        GenerationFailureCode.validation,
        'The upload is empty.',
      );
    }
    if (bytes.length > 25 * 1024 * 1024) {
      throw const GenerationFailure(
        GenerationFailureCode.validation,
        'The upload is larger than 25 MB.',
      );
    }
    final extension = switch (mimeType) {
      'image/png' => 'png',
      'image/webp' => 'webp',
      'image/jpeg' => 'jpg',
      _ => null,
    };
    if (extension == null) {
      throw const GenerationFailure(
        GenerationFailureCode.validation,
        'Choose a PNG, JPEG or WebP image.',
      );
    }
    if (kind != 'mask' && kind != 'replacement') {
      throw const GenerationFailure(
        GenerationFailureCode.validation,
        'The upload type is invalid.',
      );
    }
    final folder = kind == 'mask' ? 'masks' : 'replacements';
    final path = '$uid/projects/$projectId/$folder/$editId.$extension';
    try {
      await _client.storage
          .from(bucket)
          .uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(
              contentType: mimeType,
              cacheControl: '3600',
              upsert: true,
            ),
          );
      return path;
    } on StorageException {
      throw const GenerationFailure(
        GenerationFailureCode.providerUnavailable,
        'The edit asset could not be uploaded. Check your connection and retry.',
      );
    } catch (error) {
      throw _mapUnexpected(error);
    }
  }

  static GenerationFailure _mapPostgrest(PostgrestException error) {
    switch (error.code) {
      case '42501':
      case 'PGRST301':
        return const GenerationFailure(
          GenerationFailureCode.unauthorized,
          'You do not have access to this generation job.',
        );
      case 'PGRST116':
        return const GenerationFailure(
          GenerationFailureCode.notFound,
          'This item no longer exists.',
        );
    }
    final message = error.message.toLowerCase();
    if (message.contains('jwt') || message.contains('permission')) {
      return const GenerationFailure(
        GenerationFailureCode.unauthorized,
        'Your session has expired. Sign in again.',
      );
    }
    if (message.contains('fetch') || message.contains('network')) {
      return const GenerationFailure(
        GenerationFailureCode.network,
        'No connection. Check your network and try again.',
      );
    }
    return const GenerationFailure(
      GenerationFailureCode.unknown,
      'The generation job could not be loaded. Please try again.',
    );
  }

  static GenerationFailure _mapUnexpected(Object error) {
    if (error is GenerationFailure) return error;
    final message = error.toString().toLowerCase();
    if (message.contains('socket') || message.contains('network')) {
      return const GenerationFailure(
        GenerationFailureCode.network,
        'No connection. Check your network and try again.',
      );
    }
    return const GenerationFailure(
      GenerationFailureCode.unknown,
      'Something went wrong. Check your connection and try again.',
    );
  }
}
