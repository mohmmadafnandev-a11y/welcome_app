import { createRemoteJWKSet, jwtVerify } from "npm:jose@6.3.1";
import { AppError } from "./errors.ts";

const JWKS_URL =
  "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com";

let jwks: ReturnType<typeof createRemoteJWKSet> | null = null;

function firebaseJwks(): ReturnType<typeof createRemoteJWKSet> {
  if (!jwks) jwks = createRemoteJWKSet(new URL(JWKS_URL));
  return jwks;
}

function bearerToken(request: Request): string {
  const header = request.headers.get("authorization") ?? "";
  const match = /^Bearer\s+(.+)$/i.exec(header.trim());
  if (!match?.[1]) {
    throw new AppError(
      "unauthorized",
      "Your session has expired. Sign in again.",
      401,
    );
  }
  return match[1].trim();
}

/**
 * Verifies the Firebase ID token with Google's public secure-token keys. The
 * Edge Function is deployed with `--no-verify-jwt` because Firebase tokens are
 * not signed by Supabase; this function is the equivalent security boundary.
 */
export async function requireFirebaseUser(
  request: Request,
  firebaseProjectId: string,
): Promise<{ uid: string; emailVerified: boolean }> {
  const token = bearerToken(request);
  let payload: Record<string, unknown>;
  try {
    const result = await jwtVerify(token, firebaseJwks(), {
      issuer: `https://securetoken.google.com/${firebaseProjectId}`,
      audience: firebaseProjectId,
      clockTolerance: 60,
    });
    payload = result.payload as Record<string, unknown>;
  } catch {
    throw new AppError(
      "unauthorized",
      "Your session is not valid. Sign in again.",
      401,
    );
  }

  const uid = typeof payload.sub === "string" ? payload.sub.trim() : "";
  if (!uid || uid.length > 100) {
    throw new AppError(
      "unauthorized",
      "Your session is not valid. Sign in again.",
      401,
    );
  }
  const emailVerified = payload.email_verified === true;
  if (!emailVerified) {
    throw new AppError(
      "unverified",
      "Verify your email address before generating thumbnails.",
      403,
    );
  }
  return { uid, emailVerified };
}
