import { assertConfigured, config } from "../_shared/config.ts";
import { AppError, toSafeFailure } from "../_shared/errors.ts";
import { requireFirebaseUser } from "../_shared/firebase-auth.ts";
import {
  cancelJob,
  keepEdit,
  loadJobView,
  resumeJob,
  retryJob,
  startEdit,
  startGeneration,
} from "../_shared/job-runner.ts";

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
  if (length > 256 * 1024) {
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
    return json({ ok: true, service: "stillcraft-generation-worker" });
  }
  if (request.method !== "POST") {
    return json({ error: { code: "validation", message: "Method not allowed." } }, 405);
  }

  try {
    assertConfigured();
    const user = await requireFirebaseUser(request, config.firebaseProjectId);
    const body = await readBody(request);
    const action = actionOf(body);

    switch (action) {
      case "start": {
        const view = await startGeneration({
          uid: user.uid,
          projectId: String(body.projectId ?? ""),
          jobId: String(body.jobId ?? ""),
          clientRequestId: String(body.clientRequestId ?? ""),
        });
        return json(view, 202);
      }
      case "edit": {
        const view = await startEdit({
          uid: user.uid,
          projectId: String(body.projectId ?? ""),
          jobId: String(body.jobId ?? ""),
          clientRequestId: String(body.clientRequestId ?? ""),
          parentImageId: String(body.parentImageId ?? ""),
          instruction: String(body.instruction ?? ""),
          mode: String(body.mode ?? "whole_image"),
          maskPath: body.maskPath ? String(body.maskPath) : undefined,
          replacementPath: body.replacementPath
            ? String(body.replacementPath)
            : undefined,
        });
        return json(view, 202);
      }
      case "job": {
        const view = await loadJobView(user.uid, String(body.jobId ?? ""));
        return json(view);
      }
      case "resume": {
        const view = await resumeJob(user.uid, String(body.jobId ?? ""));
        return json(view, 202);
      }
      case "retry": {
        const view = await retryJob(
          user.uid,
          String(body.jobId ?? ""),
          body.outputId ? String(body.outputId) : undefined,
        );
        return json(view, 202);
      }
      case "cancel": {
        const view = await cancelJob(user.uid, String(body.jobId ?? ""));
        return json(view);
      }
      case "keep-edit": {
        const result = await keepEdit(user.uid, String(body.editId ?? ""));
        return json(result);
      }
      default:
        throw new AppError("validation", "Unknown generation action.", 400);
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
      console.error("generation-worker is not configured", message);
      return json(
        {
          error: {
            code: "not_configured",
            message: "Generation is not configured on the server.",
          },
        },
        503,
      );
    }
    console.error("generation-worker failed", error);
    const safe = toSafeFailure(error);
    return json(
      { error: { code: safe.code, message: safe.message } },
      safe.status,
    );
  }
});
