/// User-safe project/storage failures. Raw PostgREST and Storage errors are
/// mapped to these messages and never rendered directly.
enum ProjectFailureCode {
  notConfigured,
  unauthorized,
  notFound,
  network,
  storage,
  conflict,
  validation,
  unknown,
}

class ProjectFailure implements Exception {
  const ProjectFailure(this.code, this.message);

  final ProjectFailureCode code;
  final String message;

  @override
  String toString() => 'ProjectFailure($code): $message';
}

String projectErrorMessage(Object error) {
  if (error is ProjectFailure) return error.message;
  return 'Something went wrong. Check your connection and try again.';
}
