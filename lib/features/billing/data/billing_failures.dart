import 'package:functions_client/functions_client.dart';

enum BillingFailureCode {
  notConfigured,
  unauthorized,
  notFound,
  network,
  validation,
  insufficientCredits,
  demoDisabled,
  unknown,
}

class BillingFailure implements Exception {
  const BillingFailure(this.code, this.message);

  final BillingFailureCode code;
  final String message;

  bool get retryable =>
      code != BillingFailureCode.notConfigured &&
      code != BillingFailureCode.unauthorized &&
      code != BillingFailureCode.validation &&
      code != BillingFailureCode.demoDisabled;

  factory BillingFailure.fromFunction(FunctionException error) {
    final details = error.details;
    final payload = details is Map
        ? Map<String, dynamic>.from(details)
        : const <String, dynamic>{};
    final errorBody = payload['error'];
    final body = errorBody is Map
        ? Map<String, dynamic>.from(errorBody)
        : payload;
    final code = (body['code'] as String?) ?? '';
    final message = (body['message'] as String?)?.trim() ?? '';

    switch (code) {
      case 'not_configured':
        return const BillingFailure(
          BillingFailureCode.notConfigured,
          'Planning and credits are not configured on this server.',
        );
      case 'unauthorized':
      case 'unverified':
        return BillingFailure(
          BillingFailureCode.unauthorized,
          message.isEmpty ? 'Sign in again to manage your plan.' : message,
        );
      case 'not_found':
        return BillingFailure(
          BillingFailureCode.notFound,
          message.isEmpty ? 'This plan is no longer available.' : message,
        );
      case 'validation':
        return BillingFailure(
          BillingFailureCode.validation,
          message.isEmpty ? 'That request is not valid.' : message,
        );
      case 'insufficient_credits':
        return BillingFailure(
          BillingFailureCode.insufficientCredits,
          message.isEmpty
              ? 'You do not have enough credits. View plans or buy credits.'
              : message,
        );
      case 'capability_unavailable':
        return BillingFailure(
          BillingFailureCode.demoDisabled,
          message.isEmpty
              ? 'Plan changes are disabled on this server.'
              : message,
        );
    }

    if (error.status == 0) {
      return const BillingFailure(
        BillingFailureCode.network,
        'No connection to the billing service. Check your network and retry.',
      );
    }
    if (error.status == 401 || error.status == 403) {
      return const BillingFailure(
        BillingFailureCode.unauthorized,
        'Your session has expired. Sign in again.',
      );
    }
    return const BillingFailure(
      BillingFailureCode.unknown,
      'Your plan could not be updated. Please try again.',
    );
  }
}

String billingErrorMessage(Object error) {
  if (error is BillingFailure) return error.message;
  return 'Plan and credit details could not be loaded. Try again.';
}
