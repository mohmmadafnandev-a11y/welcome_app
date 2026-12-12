import { assertBillingConfigured, config } from "../_shared/config.ts";
import {
  AppError,
  toSafeFailure,
} from "../_shared/errors.ts";
import { requireFirebaseUser } from "../_shared/firebase-auth.ts";
import {
  creditPacks,
  plansPayload,
  summary,
  transactionHistory,
  upgradeDemo,
} from "../_shared/billing.ts";

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, GET, OPTIONS",
};

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...CORS_HEADERS,
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": "no-store",
    },
  });
}

async function readBody(request: Request): Promise<Record<string, unknown>> {
  const length = Number(request.headers.get("content-length") ?? "0");
  if (length > 64 * 1024) {
    throw new AppError("validation", "The request is too large.", 413);
  }
  let body: unknown;
  try {
    body = await request.json();
  } catch {
    throw new AppError("validation", "The request body is invalid.", 400);
  }
  if (!body || typeof body !== "object" || Array.isArray(body)) {
    throw new AppError("validation", "The request body is invalid.", 400);
  }
  return body as Record<string, unknown>;
}

function actionOf(body: Record<string, unknown>): string {
  const action = typeof body.action === "string" ? body.action.trim() : "";
  if (!action) {
    throw new AppError("validation", "The action is required.", 400);
  }
  return action;
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") {
    return new Response("ok", { headers: CORS_HEADERS });
  }
  if (request.method === "GET") {
    return json({ ok: true, service: "stillcraft-billing-worker" });
  }
  if (request.method !== "POST") {
    return json(
      { error: { code: "validation", message: "Method not allowed." } },
      405,
    );
  }

  try {
    assertBillingConfigured();
    const user = await requireFirebaseUser(request, config.firebaseProjectId);
    const body = await readBody(request);

    switch (actionOf(body)) {
      case "summary":
        return json(await summary(user.uid));
      case "plans":
        return json(await plansPayload(user.uid));
      case "upgrade": {
        await upgradeDemo(user.uid, String(body.planId ?? ""));
        return json(await summary(user.uid));
      }
      case "history":
        return json({
          transactions: await transactionHistory(
            user.uid,
            body.limit,
            body.offset,
          ),
        });
      case "packs":
        return json(await creditPacks());
      default:
        throw new AppError("validation", "Unknown billing action.", 400);
    }
  } catch (error) {
    if (error instanceof AppError) {
      return json(
        { error: { code: error.code, message: error.userMessage } },
        error.status,
      );
    }
    const message = error instanceof Error ? error.message : String(error);
    if (message.includes("Missing required Edge Function secret")) {
      console.error("billing-worker is not configured", message);
      return json(
        {
          error: {
            code: "not_configured",
            message: "Billing is not configured on the server.",
          },
        },
        503,
      );
    }
    console.error("billing-worker failed", error);
    const safe = toSafeFailure(error);
    return json(
      { error: { code: safe.code, message: safe.message } },
      safe.status,
    );
  }
});
