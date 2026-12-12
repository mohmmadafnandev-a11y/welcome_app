import 'package:functions_client/functions_client.dart';

/// User-safe generation failures. Provider text and secrets never reach here.
enum GenerationFailureCode {
  notConfigured,
  unauthorized,
  notFound,
  network,
  validation,
  capabilityUnavailable,
  insufficientCredits,
  rateLimited,
  timeout,
  providerUnavailable,
  partial,
  cancelled,
  conflict,
  unknown,
}

class GenerationFailure implements Exception {
  const GenerationFailure(this.code, this.message);

  final GenerationFailureCode code;
  final String message;

  bool get retryable =>
      code != GenerationFailureCode.notConfigured &&
      code != GenerationFailureCode.unauthorized &&
      code != GenerationFailureCode.capabilityUnavailable &&
      code != GenerationFailureCode.validation;

  factory GenerationFailure.fromFunction(FunctionException error) {
    final details = error.details;
    Map<String, dynamic>? payload;
    if (details is Map) payload = Map<String, dynamic>.from(details);
    final errorBody = payload?['error'];
    final body = errorBody is Map
        ? Map<String, dynamic>.from(errorBody)
        : payload;
    final code = (body?['code'] as String?) ?? '';
    final message = (body?['message'] as String?)?.trim() ?? '';

    switch (code) {
      case 'not_configured':
        return const GenerationFailure(
          GenerationFailureCode.notConfigured,
          'Generation is not configured on the server.',
        );
      case 'unauthorized':
      case 'unverified':
        return GenerationFailure(
          GenerationFailureCode.unauthorized,
          message.isEmpty ? 'Verify your session and try again.' : message,
        );
      case 'not_found':
        return GenerationFailure(
          GenerationFailureCode.notFound,
          message.isEmpty ? 'This item no longer exists.' : message,
        );
      case 'validation':
        return GenerationFailure(
          GenerationFailureCode.validation,
          message.isEmpty ? 'Check the request and try again.' : message,
        );
      case 'capability_unavailable':
        return GenerationFailure(
          GenerationFailureCode.capabilityUnavailable,
          message.isEmpty
              ? 'This model does not support the requested edit.'
              : message,
        );
      case 'insufficient_credits':
        return GenerationFailure(
          GenerationFailureCode.insufficientCredits,
          message.isEmpty
              ? 'You do not have enough credits. View plans or buy credits.'
              : message,
        );
      case 'rate_limited':
        return GenerationFailure(
          GenerationFailureCode.rateLimited,
          message.isEmpty
              ? 'The provider is busy. Wait a moment and retry.'
              : message,
        );
      case 'provider_timeout':
        return GenerationFailure(
          GenerationFailureCode.timeout,
          message.isEmpty
              ? 'The provider timed out. Retry this variation.'
              : message,
        );
      case 'provider_unavailable':
      case 'provider_invalid':
      case 'orchestration_failed':
        return GenerationFailure(
          GenerationFailureCode.providerUnavailable,
          message.isEmpty
              ? 'The AI provider could not complete this request. Retry.'
              : message,
        );
      case 'storage_failed':
        return GenerationFailure(
          GenerationFailureCode.providerUnavailable,
          message.isEmpty ? 'The result could not be saved. Retry.' : message,
        );
      case 'conflict':
        return GenerationFailure(
          GenerationFailureCode.conflict,
          message.isEmpty ? 'A matching request already exists.' : message,
        );
      case 'cancelled':
        return const GenerationFailure(
          GenerationFailureCode.cancelled,
          'Generation was cancelled.',
        );
    }

    if (error.status == 0) {
      return const GenerationFailure(
        GenerationFailureCode.network,
        'No connection to the generation service. Check your network and retry.',
      );
    }
    if (error.status == 401 || error.status == 403) {
      return const GenerationFailure(
        GenerationFailureCode.unauthorized,
        'Your session has expired. Sign in again.',
      );
    }
    if (error.status == 404) {
      return const GenerationFailure(
        GenerationFailureCode.notFound,
        'This generation item no longer exists.',
      );
    }
    if (error.status == 402) {
      return const GenerationFailure(
        GenerationFailureCode.insufficientCredits,
        'You do not have enough credits. View plans or buy credits.',
      );
    }
    if (error.status == 429) {
      return const GenerationFailure(
        GenerationFailureCode.rateLimited,
        'The provider is busy. Wait a moment and retry.',
      );
    }
    if (error.status >= 500) {
      return const GenerationFailure(
        GenerationFailureCode.providerUnavailable,
        'The generation service is temporarily unavailable. Retry shortly.',
      );
    }
    return const GenerationFailure(
      GenerationFailureCode.unknown,
      'Generation could not be started. Please try again.',
    );
  }
}

String generationErrorMessage(Object error) {
  if (error is GenerationFailure) return error.message;
  return 'Generation could not be completed. Check your connection and retry.';
}
