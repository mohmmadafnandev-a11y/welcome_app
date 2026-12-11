import 'package:flutter/foundation.dart';

/// A durable generation or edit job owned by one Firebase user.
@immutable
class GenerationJob {
  const GenerationJob({
    required this.id,
    required this.ownerUid,
    required this.projectId,
    required this.type,
    required this.status,
    required this.provider,
    required this.textModel,
    required this.imageModel,
    required this.requestedCount,
    required this.completedCount,
    required this.failedCount,
    required this.errorCode,
    required this.errorMessage,
    required this.cancelRequested,
    required this.createdAt,
    required this.updatedAt,
    required this.finishedAt,
    this.projectTitle = '',
  });

  final String id;
  final String ownerUid;
  final String projectId;
  final GenerationJobType type;
  final GenerationJobStatus status;
  final String provider;
  final String? textModel;
  final String? imageModel;
  final int requestedCount;
  final int completedCount;
  final int failedCount;
  final String? errorCode;
  final String? errorMessage;
  final bool cancelRequested;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? finishedAt;
  final String projectTitle;

  bool get isGenerate => type == GenerationJobType.generate;
  bool get isEdit => type == GenerationJobType.edit;
  bool get isActive => status.isActive;
  bool get isTerminal => status.isTerminal;
  bool get hasResults => completedCount > 0;
  bool get canRetry =>
      status == GenerationJobStatus.failed ||
      status == GenerationJobStatus.partiallyCompleted;

  String get displayTitle {
    final title = projectTitle.trim();
    return title.isEmpty ? 'Untitled thumbnail' : title;
  }

  String get countsLabel => '$completedCount of $requestedCount';

  int get pendingCount =>
      (requestedCount - completedCount - failedCount).clamp(0, 5);

  factory GenerationJob.fromMap(Map<String, dynamic> map) {
    final project = map['project'];
    Map<String, dynamic>? projectMap;
    if (project is Map) projectMap = Map<String, dynamic>.from(project);

    return GenerationJob(
      id: (map['id'] as String?) ?? '',
      ownerUid: (map['firebase_uid'] as String?) ?? '',
      projectId: (map['project_id'] as String?) ?? '',
      type: GenerationJobType.fromStorage(map['job_type']),
      status: GenerationJobStatus.fromStorage(map['status']),
      provider: (map['provider'] as String?) ?? 'siliconflow',
      textModel: _nullable(map['text_model']),
      imageModel: _nullable(map['image_model']),
      requestedCount: _int(map['requested_count'], 1).clamp(1, 5),
      completedCount: _int(map['completed_count'], 0).clamp(0, 5),
      failedCount: _int(map['failed_count'], 0).clamp(0, 5),
      errorCode: _nullable(map['error_code']),
      errorMessage: _nullable(map['error_message']),
      cancelRequested: map['cancel_requested'] == true,
      createdAt: _date(map['created_at']) ?? DateTime.now().toUtc(),
      updatedAt: _date(map['updated_at']) ?? DateTime.now().toUtc(),
      finishedAt: _date(map['finished_at']),
      projectTitle:
          (projectMap?['video_title'] as String?) ??
          (map['project_title'] as String?) ??
          '',
    );
  }

  GenerationJob copyWith({
    GenerationJobStatus? status,
    int? completedCount,
    int? failedCount,
    String? errorCode,
    String? errorMessage,
    bool? cancelRequested,
    DateTime? updatedAt,
    DateTime? finishedAt,
  }) {
    return GenerationJob(
      id: id,
      ownerUid: ownerUid,
      projectId: projectId,
      type: type,
      status: status ?? this.status,
      provider: provider,
      textModel: textModel,
      imageModel: imageModel,
      requestedCount: requestedCount,
      completedCount: completedCount ?? this.completedCount,
      failedCount: failedCount ?? this.failedCount,
      errorCode: errorCode ?? this.errorCode,
      errorMessage: errorMessage ?? this.errorMessage,
      cancelRequested: cancelRequested ?? this.cancelRequested,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      finishedAt: finishedAt ?? this.finishedAt,
      projectTitle: projectTitle,
    );
  }

  static String? _nullable(Object? value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }

  static int _int(Object? value, int fallback) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse('${value ?? ''}') ?? fallback;
  }

  static DateTime? _date(Object? value) {
    if (value is String && value.isNotEmpty) {
      return DateTime.tryParse(value)?.toLocal();
    }
    return null;
  }
}

enum GenerationJobType {
  generate('generate', 'Generation'),
  edit('edit', 'Edit');

  const GenerationJobType(this.storageValue, this.label);

  final String storageValue;
  final String label;

  static GenerationJobType fromStorage(Object? value) {
    return value == edit.storageValue ? edit : generate;
  }
}

enum GenerationJobStatus {
  queued('queued', 'Queued'),
  preparing('preparing', 'Planning the composition'),
  generating('generating', 'Creating thumbnails'),
  saving('saving', 'Saving results'),
  completed('completed', 'Completed'),
  partiallyCompleted('partially_completed', 'Partially completed'),
  failed('failed', 'Generation failed'),
  cancelled('cancelled', 'Cancelled');

  const GenerationJobStatus(this.storageValue, this.label);

  final String storageValue;
  final String label;

  bool get isActive =>
      this == queued ||
      this == preparing ||
      this == generating ||
      this == saving;

  bool get isTerminal => !isActive;

  static GenerationJobStatus fromStorage(Object? value) {
    final text = value?.toString() ?? '';
    for (final status in values) {
      if (status.storageValue == text) return status;
    }
    return queued;
  }
}

/// A job plus its independently managed variations and project label.
@immutable
class GenerationJobView {
  const GenerationJobView({
    required this.job,
    required this.outputs,
    this.projectTitle = '',
  });

  final GenerationJob job;
  final List<GenerationOutput> outputs;
  final String projectTitle;

  bool get hasCompletedOutputs =>
      outputs.any((output) => output.isCompleted && output.imageId != null);
  List<GenerationOutput> get completedOutputs =>
      outputs.where((output) => output.isCompleted).toList(growable: false);
  List<GenerationOutput> get failedOutputs =>
      outputs.where((output) => output.isFailed).toList(growable: false);

  factory GenerationJobView.fromResponse(Map<String, dynamic> response) {
    final jobMap = response['job'];
    final outputList = response['outputs'];
    return GenerationJobView(
      job: GenerationJob.fromMap(
        jobMap is Map ? Map<String, dynamic>.from(jobMap) : const {},
      ),
      outputs: outputList is List
          ? outputList
                .whereType<Map>()
                .map(
                  (row) =>
                      GenerationOutput.fromMap(Map<String, dynamic>.from(row)),
                )
                .toList(growable: false)
          : const [],
      projectTitle: (response['projectTitle'] as String?) ?? '',
    );
  }

  GenerationJobView withProjectTitle(String title) {
    return GenerationJobView(
      job: job,
      outputs: outputs,
      projectTitle: title.isEmpty ? projectTitle : title,
    );
  }
}

@immutable
class GenerationOutput {
  const GenerationOutput({
    required this.id,
    required this.jobId,
    required this.projectId,
    required this.variationIndex,
    required this.status,
    required this.imageId,
    required this.parentImageId,
    required this.editInstruction,
    required this.maskPath,
    required this.replacementPath,
    required this.provider,
    required this.model,
    required this.errorCode,
    required this.errorMessage,
    required this.createdAt,
    required this.finishedAt,
  });

  final String id;
  final String jobId;
  final String projectId;
  final int variationIndex;
  final GenerationOutputStatus status;
  final String? imageId;
  final String? parentImageId;
  final String editInstruction;
  final String? maskPath;
  final String? replacementPath;
  final String provider;
  final String? model;
  final String? errorCode;
  final String? errorMessage;
  final DateTime createdAt;
  final DateTime? finishedAt;

  bool get isCompleted => status == GenerationOutputStatus.completed;
  bool get isFailed => status == GenerationOutputStatus.failed;
  bool get isQueued => status == GenerationOutputStatus.queued;
  bool get canRetry =>
      status == GenerationOutputStatus.failed ||
      status == GenerationOutputStatus.cancelled;

  String get label => 'Variation $variationIndex';

  factory GenerationOutput.fromMap(Map<String, dynamic> map) {
    return GenerationOutput(
      id: (map['id'] as String?) ?? '',
      jobId: (map['job_id'] as String?) ?? '',
      projectId: (map['project_id'] as String?) ?? '',
      variationIndex: _int(map['variation_index'], 1).clamp(1, 5),
      status: GenerationOutputStatus.fromStorage(map['status']),
      imageId: _nullable(map['image_id']),
      parentImageId: _nullable(map['parent_image_id']),
      editInstruction: (map['edit_instruction'] as String?) ?? '',
      maskPath: _nullable(map['mask_path']),
      replacementPath: _nullable(map['replacement_path']),
      provider: (map['provider'] as String?) ?? 'siliconflow',
      model: _nullable(map['model']),
      errorCode: _nullable(map['error_code']),
      errorMessage: _nullable(map['error_message']),
      createdAt: _date(map['created_at']) ?? DateTime.now().toUtc(),
      finishedAt: _date(map['finished_at']),
    );
  }

  static String? _nullable(Object? value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }

  static int _int(Object? value, int fallback) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse('${value ?? ''}') ?? fallback;
  }

  static DateTime? _date(Object? value) {
    if (value is String && value.isNotEmpty) {
      return DateTime.tryParse(value)?.toLocal();
    }
    return null;
  }
}

enum GenerationOutputStatus {
  queued('queued', 'Queued'),
  generating('generating', 'Creating'),
  saving('saving', 'Saving'),
  completed('completed', 'Ready'),
  failed('failed', 'Failed'),
  cancelled('cancelled', 'Cancelled');

  const GenerationOutputStatus(this.storageValue, this.label);

  final String storageValue;
  final String label;

  static GenerationOutputStatus fromStorage(Object? value) {
    final text = value?.toString() ?? '';
    for (final status in values) {
      if (status.storageValue == text) return status;
    }
    return queued;
  }
}

/// One persisted edit in an image's history chain.
@immutable
class ImageEdit {
  const ImageEdit({
    required this.id,
    required this.ownerUid,
    required this.projectId,
    required this.parentImageId,
    required this.resultImageId,
    required this.jobId,
    required this.instruction,
    required this.mode,
    required this.maskPath,
    required this.replacementPath,
    required this.provider,
    required this.model,
    required this.status,
    required this.errorCode,
    required this.errorMessage,
    required this.keptAt,
    required this.createdAt,
    required this.completedAt,
  });

  final String id;
  final String ownerUid;
  final String projectId;
  final String parentImageId;
  final String? resultImageId;
  final String? jobId;
  final String instruction;
  final String mode;
  final String? maskPath;
  final String? replacementPath;
  final String provider;
  final String? model;
  final String status;
  final String? errorCode;
  final String? errorMessage;
  final DateTime? keptAt;
  final DateTime createdAt;
  final DateTime? completedAt;

  bool get isCompleted => status == 'completed' && resultImageId != null;
  bool get isKept => keptAt != null;
  bool get usedMask => mode == 'region' && (maskPath ?? '').isNotEmpty;

  factory ImageEdit.fromMap(Map<String, dynamic> map) {
    return ImageEdit(
      id: (map['id'] as String?) ?? '',
      ownerUid: (map['firebase_uid'] as String?) ?? '',
      projectId: (map['project_id'] as String?) ?? '',
      parentImageId: (map['parent_image_id'] as String?) ?? '',
      resultImageId: _nullable(map['result_image_id']),
      jobId: _nullable(map['job_id']),
      instruction: (map['instruction'] as String?) ?? '',
      mode: (map['mode'] as String?) ?? 'whole_image',
      maskPath: _nullable(map['mask_path']),
      replacementPath: _nullable(map['replacement_path']),
      provider: (map['provider'] as String?) ?? 'siliconflow',
      model: _nullable(map['model']),
      status: (map['status'] as String?) ?? 'processing',
      errorCode: _nullable(map['error_code']),
      errorMessage: _nullable(map['error_message']),
      keptAt: _date(map['kept_at']),
      createdAt: _date(map['created_at']) ?? DateTime.now().toUtc(),
      completedAt: _date(map['completed_at']),
    );
  }

  static String? _nullable(Object? value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }

  static DateTime? _date(Object? value) {
    if (value is String && value.isNotEmpty) {
      return DateTime.tryParse(value)?.toLocal();
    }
    return null;
  }
}
