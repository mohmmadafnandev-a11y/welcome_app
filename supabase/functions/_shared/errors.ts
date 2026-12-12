/** Typed, user-safe failures for the generation worker. */

export type SafeErrorCode =
  | "not_configured"
  | "unauthorized"
  | "unverified"
  | "not_found"
  | "validation"
  | "capability_unavailable"
  | "rate_limited"
  | "insufficient_credits"
  | "provider_timeout"
  | "provider_unavailable"
  | "provider_invalid"
  | "orchestration_failed"
  | "storage_failed"
  | "conflict"
  | "cancelled"
  | "unknown";

export class AppError extends Error {
  readonly code: SafeErrorCode;
  readonly status: number;
  readonly userMessage: string;
  readonly retryable: boolean;

  constructor(
    code: SafeErrorCode,
    userMessage: string,
    status = 400,
    retryable = false,
  ) {
    super(userMessage);
    this.name = "AppError";
    this.code = code;
    this.status = status;
    this.userMessage = userMessage;
    this.retryable = retryable;
  }
}

export function validationError(message: string): AppError {
  return new AppError("validation", message, 422);
}

export function notFound(message = "This item no longer exists."): AppError {
  return new AppError("not_found", message, 404);
}

export function unauthorized(): AppError {
  return new AppError(
    "unauthorized",
    "Your session has expired. Sign in again.",
    401,
  );
}

export function capabilityUnavailable(message: string): AppError {
  return new AppError("capability_unavailable", message, 422);
}

export function insufficientCredits(): AppError {
  return new AppError(
    "insufficient_credits",
    "You do not have enough credits for this request. View plans or buy credits.",
    402,
  );
}

export function providerError(status: number, message: string): AppError {
  if (status === 429) {
    return new AppError(
      "rate_limited",
      "The image provider is busy. Wait a moment and retry.",
      429,
      true,
    );
  }
  if (status === 401 || status === 403) {
    return new AppError(
      "provider_unavailable",
      "The image provider rejected the server credentials.",
      502,
      false,
    );
  }
  if (status === 408 || status === 504) {
    return new AppError(
      "provider_timeout",
      "The image provider timed out. Retry this variation.",
      504,
      true,
    );
  }
  if (status >= 500) {
    return new AppError(
      "provider_unavailable",
      "The image provider is temporarily unavailable. Retry shortly.",
      502,
      true,
    );
  }
  // Never forward provider text: it may contain request identifiers or keys.
  return new AppError(
    "provider_invalid",
    "The image provider could not complete this request.",
    502,
    true,
  );
}

export function toSafeFailure(error: unknown): {
  code: SafeErrorCode;
  message: string;
  status: number;
  retryable: boolean;
} {
  if (error instanceof AppError) {
    return {
      code: error.code,
      message: error.userMessage,
      status: error.status,
      retryable: error.retryable,
    };
  }
  return {
    code: "unknown",
    message: "Something went wrong. Check your connection and retry.",
    status: 500,
    retryable: true,
  };
}
