import { config } from "./config.ts";
import {
  capabilityUnavailable,
  AppError,
  insufficientCredits,
} from "./errors.ts";
import {
  editCapabilities,
  imageCapabilities,
  maskUnavailableMessage as maskMessage,
  parseAspectRatio,
  parseStyle,
  parseStyleDetail,
  requireImageSize,
  validateImageCount,
  validateProviderSelection,
} from "./capabilities.ts";
import { serviceClient } from "./db.ts";
import {
  chargeJob,
  chargeJobRetry,
  chargeOutputRetry,
  creditBalance,
  creditCosts,
  refundFailedOutputs,
  refundUnstartedJob,
  reverseCharge,
  reverseJobRetry,
  reverseOutputRetry,
} from "./billing.ts";
import { orchestrate, type OrchestrationReference } from "./orchestrator.ts";
import {
  buildFinalPrompt,
  type ThumbnailPlan,
} from "./prompt.ts";
import {
  buildGeneratedPath,
  extensionForMime,
  requireId,
  requireOwnedProjectPath,
} from "./paths.ts";
import {
  downloadImage,
  readImageDimensions,
  requestImage,
  sniffImageMime,
  toDataUrl,
} from "./siliconflow.ts";

type Row = Record<string, unknown>;

const ACTIVE_STATUSES = ["queued", "preparing", "generating", "saving"];
const TERMINAL_STATUSES = [
  "completed",
  "partially_completed",
  "failed",
  "cancelled",
];

declare const EdgeRuntime:
  | { waitUntil?: (promise: Promise<unknown>) => void }
  | undefined;

function nowIso(): string {
  return new Date().toISOString();
}

function asString(value: unknown, fallback = ""): string {
  return typeof value === "string" ? value : fallback;
}

function asStringArray(value: unknown): string[] {
  return Array.isArray(value)
    ? value.map((item) => String(item ?? "").trim()).filter(Boolean)
    : [];
}

function requestOf(job: Row): Row {
  const value = job.request;
  return value && typeof value === "object" && !Array.isArray(value)
    ? (value as Row)
    : {};
}

function dispatch(task: () => Promise<unknown>): void {
  const promise = task().catch((error) => {
    console.error("generation worker task failed", error);
  });
  if (typeof EdgeRuntime !== "undefined" && EdgeRuntime?.waitUntil) {
    EdgeRuntime.waitUntil(promise);
  } else {
    // Local `supabase functions serve` and tests provide EdgeRuntime; the
    // fallback must not block the HTTP response.
    void promise;
  }
}

// ---------------------------------------------------------------------------
// Reads
// ---------------------------------------------------------------------------

async function loadProject(uid: string, projectId: string): Promise<Row> {
  const db = serviceClient();
  const { data, error } = await db
    .from("projects")
    .select("*")
    .eq("id", projectId)
    .eq("firebase_uid", uid)
    .maybeSingle();
  if (error) {
    if (error.code === "PGRST116") throw new AppError("not_found", "This project no longer exists.", 404);
    throw new AppError("unknown", "The project could not be loaded.", 500, true);
  }
  if (!data) {
    throw new AppError("not_found", "This project no longer exists.", 404);
  }
  return data as Row;
}

async function loadOwnedJob(uid: string, jobId: string): Promise<Row> {
  const db = serviceClient();
  const { data, error } = await db
    .from("generation_jobs")
    .select("*")
    .eq("id", jobId)
    .eq("firebase_uid", uid)
    .maybeSingle();
  if (error && error.code !== "PGRST116") {
    throw new AppError("unknown", "The generation job could not be loaded.", 500, true);
  }
  if (!data) {
    throw new AppError("not_found", "This generation job no longer exists.", 404);
  }
  return data as Row;
}

async function findByClientRequest(
  uid: string,
  clientRequestId: string,
): Promise<Row | null> {
  const db = serviceClient();
  const { data } = await db
    .from("generation_jobs")
    .select("*")
    .eq("firebase_uid", uid)
    .eq("client_request_id", clientRequestId)
    .maybeSingle();
  return (data as Row | null) ?? null;
}

async function findByJobId(uid: string, jobId: string): Promise<Row | null> {
  const db = serviceClient();
  const { data } = await db
    .from("generation_jobs")
    .select("id")
    .eq("firebase_uid", uid)
    .eq("id", jobId)
    .maybeSingle();
  return (data as Row | null) ?? null;
}

export async function loadJobView(
  uid: string,
  jobId: string,
): Promise<Row> {
  const db = serviceClient();
  const job = await loadOwnedJob(uid, jobId);
  const [{ data: outputs }, { data: project }] = await Promise.all([
    db
      .from("generation_outputs")
      .select("*")
      .eq("job_id", jobId)
      .eq("firebase_uid", uid)
      .order("variation_index", { ascending: true }),
    db
      .from("projects")
      .select("id, video_title")
      .eq("id", job.project_id)
      .eq("firebase_uid", uid)
      .maybeSingle(),
  ]);
  return {
    job,
    outputs: (outputs ?? []) as Row[],
    projectTitle: (project as Row | null)?.video_title ?? "",
  };
}

// ---------------------------------------------------------------------------
// Project + reference loading
// ---------------------------------------------------------------------------

async function loadReferences(
  uid: string,
  projectId: string,
): Promise<OrchestrationReference[]> {
  const db = serviceClient();
  const { data, error } = await db
    .from("project_images")
    .select("id, category, storage_path, mime_type, created_at")
    .eq("project_id", projectId)
    .eq("firebase_uid", uid)
    .eq("kind", "uploaded")
    .order("created_at", { ascending: true })
    .limit(12);
  if (error) {
    throw new AppError("unknown", "The project references could not be loaded.", 500, true);
  }

  const priority: Record<string, number> = {
    character: 0,
    background: 1,
    object: 2,
    other: 3,
  };
  const rows = ((data ?? []) as Row[])
    .sort(
      (a, b) =>
        (priority[asString(a.category)] ?? 9) -
        (priority[asString(b.category)] ?? 9),
    )
    .slice(0, config.maxReferenceImages);

  const references: OrchestrationReference[] = [];
  for (const row of rows) {
    const path = asString(row.storage_path);
    if (!path) continue;
    try {
      const { data: blob, error: downloadError } = await db.storage
        .from(config.bucket)
        .download(path);
      if (downloadError || !blob) continue;
      const bytes = new Uint8Array(await blob.arrayBuffer());
      const mime =
        sniffImageMime(bytes) || asString(row.mime_type, "image/jpeg");
      references.push({
        index: references.length + 1,
        category: asString(row.category, "other"),
        mimeType: mime,
        dataUrl: toDataUrl(bytes, mime),
      });
    } catch {
      // A single unreadable reference must not invent a replacement. Skip it
      // and let the orchestrator work with the remaining real references.
    }
  }
  return references;
}

// ---------------------------------------------------------------------------
// Job creation
// ---------------------------------------------------------------------------

export async function startGeneration(args: {
  uid: string;
  projectId: string;
  jobId: string;
  clientRequestId: string;
}): Promise<Row> {
  const projectId = requireId(args.projectId, "project");
  const jobId = requireId(args.jobId, "job");
  const clientRequestId = requireId(args.clientRequestId, "request");
  const project = await loadProject(args.uid, projectId);

  const existing = await findByClientRequest(args.uid, clientRequestId);
  if (existing) return loadJobView(args.uid, asString(existing.id));

  const count = validateImageCount(
    Number(project.image_quantity ?? 1),
  );
  const ratio = parseAspectRatio(project.aspect_ratio);
  const styleValue = asString(project.style);
  const style = parseStyle(styleValue);
  const styleDetail = parseStyleDetail(styleValue);
  validateProviderSelection(config.imageModel, ratio);

  const costs = await creditCosts();
  const requiredCredits = count * costs.generation;
  await chargeJob(args.uid, jobId, requiredCredits, "generate");

  const db = serviceClient();
  const { data, error } = await db
    .from("generation_jobs")
    .insert({
      id: jobId,
      firebase_uid: args.uid,
      project_id: projectId,
      job_type: "generate",
      status: "queued",
      provider: "siliconflow",
      text_model: config.openRouterModel,
      image_model: config.imageModel,
      requested_count: count,
      client_request_id: clientRequestId,
      request: {
        aspect_ratio: ratio,
        style,
        style_detail: styleDetail || undefined,
        reference_count: 0,
      },
    })
    .select("id")
    .single();

  if (error) {
    if (error.code === "23505") {
      // The same job already exists (a resubmitted request). Do not reverse a
      // charge that belongs to it.
      const sameJob = await findByJobId(args.uid, jobId);
      if (sameJob) return loadJobView(args.uid, jobId);
      await reverseCharge(
        args.uid,
        jobId,
        requiredCredits,
        "Duplicate generation request was not charged",
      ).catch((reversalError) =>
        console.error("credit reversal failed", reversalError)
      );
      const duplicate = await findByClientRequest(args.uid, clientRequestId);
      if (duplicate) return loadJobView(args.uid, asString(duplicate.id));
      throw new AppError(
        "conflict",
        "A generation request already exists. Refresh and try again.",
        409,
      );
    }
    await reverseCharge(
      args.uid,
      jobId,
      requiredCredits,
      "Generation job creation failed",
    ).catch((reversalError) =>
      console.error("credit reversal failed", reversalError)
    );
    throw new AppError(
      "unknown",
      "The generation job could not be created.",
      500,
      true,
    );
  }

  dispatch(() => runGenerationJob(asString((data as Row).id)));
  return loadJobView(args.uid, jobId);
}

export async function startEdit(args: {
  uid: string;
  projectId: string;
  jobId: string;
  clientRequestId: string;
  parentImageId: string;
  instruction: string;
  mode: string;
  maskPath?: string;
  replacementPath?: string;
}): Promise<Row> {
  const projectId = requireId(args.projectId, "project");
  const jobId = requireId(args.jobId, "job");
  const clientRequestId = requireId(args.clientRequestId, "request");
  const parentImageId = requireId(args.parentImageId, "image");
  const instruction = (args.instruction ?? "").trim();
  if (instruction.length < 5 || instruction.length > 500) {
    throw new AppError(
      "validation",
      "Describe the change in 5 to 500 characters.",
      422,
    );
  }
  const mode = args.mode === "region" ? "region" : "whole_image";
  if (mode === "region" && !editCapabilities(config.editModel).supportsMask) {
    throw capabilityUnavailable(maskMessage(config.editModel));
  }
  await loadProject(args.uid, projectId);

  const db = serviceClient();
  const { data: parent, error: parentError } = await db
    .from("project_images")
    .select("id, project_id, firebase_uid, kind, storage_path, mime_type, width, height")
    .eq("id", parentImageId)
    .eq("firebase_uid", args.uid)
    .eq("project_id", projectId)
    .maybeSingle();
  if (parentError && parentError.code !== "PGRST116") {
    throw new AppError("unknown", "The image could not be loaded.", 500, true);
  }
  if (!parent || asString((parent as Row).kind) !== "generated") {
    throw new AppError(
      "not_found",
      "Only a generated thumbnail can be edited.",
      404,
    );
  }

  const existing = await findByClientRequest(args.uid, clientRequestId);
  if (existing) return loadJobView(args.uid, asString(existing.id));

  const maskPath = args.maskPath
    ? requireOwnedProjectPath(args.maskPath, { uid: args.uid, projectId })
    : null;
  const replacementPath = args.replacementPath
    ? requireOwnedProjectPath(args.replacementPath, {
        uid: args.uid,
        projectId,
      })
    : null;

  const costs = await creditCosts();
  const requiredCredits = costs.edit;
  await chargeJob(args.uid, jobId, requiredCredits, "edit");

  const { data: job, error: jobError } = await db
    .from("generation_jobs")
    .insert({
      id: jobId,
      firebase_uid: args.uid,
      project_id: projectId,
      job_type: "edit",
      status: "queued",
      provider: "siliconflow",
      text_model: null,
      image_model: config.editModel,
      requested_count: 1,
      client_request_id: clientRequestId,
      request: {
        parent_image_id: parentImageId,
        instruction,
        mode,
        mask_path: maskPath,
        replacement_path: replacementPath,
      },
    })
    .select("id")
    .single();

  if (jobError) {
    if (jobError.code === "23505") {
      const sameJob = await findByJobId(args.uid, jobId);
      if (sameJob) return loadJobView(args.uid, jobId);
    }
    await reverseCharge(
      args.uid,
      jobId,
      requiredCredits,
      "Edit job creation failed",
    ).catch((reversalError) =>
      console.error("credit reversal failed", reversalError)
    );
    if (jobError.code === "23505") {
      const duplicate = await findByClientRequest(args.uid, clientRequestId);
      if (duplicate) return loadJobView(args.uid, asString(duplicate.id));
    }
    throw new AppError("unknown", "The edit job could not be created.", 500, true);
  }

  const { error: outputError } = await db.from("generation_outputs").insert({
    id: `${jobId}-v1`,
    job_id: jobId,
    firebase_uid: args.uid,
    project_id: projectId,
    variation_index: 1,
    status: "queued",
    parent_image_id: parentImageId,
    edit_instruction: instruction,
    mask_path: maskPath,
    replacement_path: replacementPath,
    provider: "siliconflow",
    model: config.editModel,
  });
  if (outputError) {
    await db.from("generation_jobs").delete().eq("id", jobId);
    await reverseCharge(
      args.uid,
      jobId,
      requiredCredits,
      "Edit variation could not be created",
    ).catch((reversalError) =>
      console.error("credit reversal failed", reversalError)
    );
    throw new AppError("unknown", "The edit job could not be created.", 500, true);
  }

  dispatch(() => runEditJob(asString((job as Row).id)));
  return loadJobView(args.uid, jobId);
}

// ---------------------------------------------------------------------------
// Generation execution
// ---------------------------------------------------------------------------

async function setJobStatus(
  jobId: string,
  status: string,
  extra: Row = {},
): Promise<void> {
  await serviceClient()
    .from("generation_jobs")
    .update({ status, ...extra, updated_at: nowIso() })
    .eq("id", jobId)
    .in("status", ACTIVE_STATUSES);
}

async function runGenerationJob(jobId: string): Promise<void> {
  const db = serviceClient();
  const { data } = await db
    .from("generation_jobs")
    .select("*")
    .eq("id", jobId)
    .maybeSingle();
  const job = data as Row | null;
  if (!job || asString(job.job_type) !== "generate") return;
  if (TERMINAL_STATUSES.includes(asString(job.status))) return;
  if (job.cancel_requested === true) {
    await finalizeJob(jobId);
    return;
  }

  // Claim a brand-new queued job. A stale `preparing` job with no outputs is
  // also claimable; otherwise another worker already created the outputs.
  if (asString(job.status) === "queued") {
    const { data: claimed } = await db
      .from("generation_jobs")
      .update({ status: "preparing", started_at: nowIso(), updated_at: nowIso() })
      .eq("id", jobId)
      .eq("status", "queued")
      .select("id")
      .maybeSingle();
    if (!claimed) return;
  }

  const uid = asString(job.firebase_uid);
  const projectId = asString(job.project_id);
  const request = requestOf(job);
  const ratio = parseAspectRatio(request.aspect_ratio ?? job.aspect_ratio);
  const style = parseStyle(request.style ?? "ai_recommended");
  const styleDetail = asString(request.style_detail);
  const requestedCount = validateImageCount(job.requested_count ?? 1);

  try {
    const { count: existingCount } = await db
      .from("generation_outputs")
      .select("id", { count: "exact", head: true })
      .eq("job_id", jobId);

    if (!existingCount) {
      const project = await loadProject(uid, projectId);
      const references = await loadReferences(uid, projectId);
      const capabilities = imageCapabilities(config.imageModel);
      const plan: ThumbnailPlan = await orchestrate(
        {
          model: config.openRouterModel,
          project: {
            title: asString(project.video_title),
            description: asString(project.video_description),
            keywords: asStringArray(project.keywords),
            thumbnailDescription: asString(project.thumbnail_description),
            style,
            styleDetail,
            aspectRatio: ratio,
          },
          requestedCount,
          references,
          capabilities,
        },
        {
          apiKey: config.openRouterKey,
          timeoutMs: config.orchestrationTimeoutMs,
        },
      );

      const rows = plan.variations.map((_, index) => ({
        id: `${jobId}-v${index + 1}`,
        job_id: jobId,
        firebase_uid: uid,
        project_id: projectId,
        variation_index: index + 1,
        status: "queued",
        provider: "siliconflow",
        model: config.imageModel,
      }));

      // A cancellation may have arrived while the plan was being orchestrated.
      // Re-check before creating variation rows so a cancelled job never
      // produces deliverables that were not paid for.
      const { data: latestJob } = await db
        .from("generation_jobs")
        .select("status, cancel_requested")
        .eq("id", jobId)
        .maybeSingle();
      if (
        !latestJob ||
        latestJob.cancel_requested === true ||
        asString(latestJob.status) === "cancelled"
      ) {
        await db
          .from("generation_jobs")
          .update({
            status: "cancelled",
            error_code: "cancelled",
            error_message: "Generation was cancelled.",
            finished_at: nowIso(),
            updated_at: nowIso(),
          })
          .eq("id", jobId);
        return;
      }

      const { error } = await db
        .from("generation_outputs")
        .upsert(rows, { onConflict: "id", ignoreDuplicates: true });
      if (error) {
        throw new AppError("unknown", "The variation records could not be created.", 500, true);
      }

      await db
        .from("generation_jobs")
        .update({
          status: "generating",
          request: {
            ...request,
            aspect_ratio: ratio,
            style: style === "ai_recommended" ? plan.style : style,
            style_detail: styleDetail || undefined,
            reference_count: references.length,
            plan,
          },
          updated_at: nowIso(),
        })
        .eq("id", jobId);
    } else {
      await setJobStatus(jobId, "generating");
    }
  } catch (error) {
    const safe = error instanceof AppError ? error : null;
    await db
      .from("generation_jobs")
      .update({
        status: "failed",
        error_code: safe?.code ?? "orchestration_failed",
        error_message:
          safe?.userMessage ??
          "Prompt planning failed. Retry the generation.",
        finished_at: nowIso(),
        updated_at: nowIso(),
      })
      .eq("id", jobId)
      .in("status", ACTIVE_STATUSES);

    try {
      const { count: outputCount } = await db
        .from("generation_outputs")
        .select("id", { count: "exact", head: true })
        .eq("job_id", jobId);
      if (!outputCount) {
        const costs = await creditCosts();
        await refundUnstartedJob(
          uid,
          jobId,
          Number(job.billing_attempt ?? 0),
          requestedCount * costs.generation,
          "Generation failed before any variation started",
        );
      }
    } catch (refundError) {
      console.error("planning refund failed", refundError);
    }
    return;
  }

  await processOutputs(jobId);
  await finalizeJob(jobId);
}

async function processOutputs(jobId: string): Promise<void> {
  const db = serviceClient();
  const { data: jobData } = await db
    .from("generation_jobs")
    .select("*")
    .eq("id", jobId)
    .maybeSingle();
  const job = jobData as Row | null;
  if (!job) return;

  if (job.cancel_requested === true) {
    await db
      .from("generation_outputs")
      .update({
        status: "cancelled",
        finished_at: nowIso(),
        updated_at: nowIso(),
      })
      .eq("job_id", jobId)
      .eq("status", "queued");
    await finalizeJob(jobId);
    return;
  }

  const { data: outputs } = await db
    .from("generation_outputs")
    .select("*")
    .eq("job_id", jobId)
    .eq("status", "queued")
    .order("variation_index", { ascending: true });
  const queued = (outputs ?? []) as Row[];
  if (queued.length === 0) return;

  await runPool(queued, config.workerConcurrency, async (output) => {
    if (asString(job.job_type) === "edit") {
      await processEditOutput(job, output);
    } else {
      await processGenerationOutput(job, output);
    }
  });
}

async function runPool<T>(
  items: T[],
  limit: number,
  task: (item: T) => Promise<void>,
): Promise<void> {
  let cursor = 0;
  const workers = Array.from(
    { length: Math.min(Math.max(limit, 1), items.length) },
    async () => {
      while (true) {
        const index = cursor++;
        if (index >= items.length) return;
        await task(items[index]);
      }
    },
  );
  await Promise.all(workers);
}

async function claimOutput(outputId: string): Promise<Row | null> {
  const { data } = await serviceClient()
    .from("generation_outputs")
    .update({
      status: "generating",
      started_at: nowIso(),
      updated_at: nowIso(),
      error_code: null,
      error_message: null,
    })
    .eq("id", outputId)
    .eq("status", "queued")
    .select("*")
    .maybeSingle();
  return (data as Row | null) ?? null;
}

function requestedDimensions(size: string): { width: number; height: number } {
  const [width, height] = size.split("x").map(Number);
  return { width, height };
}

async function processGenerationOutput(
  job: Row,
  output: Row,
): Promise<void> {
  const db = serviceClient();
  const jobId = asString(job.id);
  const claimed = await claimOutput(asString(output.id));
  if (!claimed) return;

  const uid = asString(job.firebase_uid);
  const projectId = asString(job.project_id);
  const outputId = asString(output.id);
  const index = Number(output.variation_index ?? 1);
  const request = requestOf(job);
  const plan = request.plan as ThumbnailPlan | undefined;
  const ratio = parseAspectRatio(request.aspect_ratio ?? "16:9");
  const requestedStyle = parseStyle(request.style ?? "ai_recommended");
  const styleDetail = asString(request.style_detail);
  const size = requireImageSize(imageCapabilities(config.imageModel), ratio);

  try {
    if (!plan) {
      throw new AppError(
        "orchestration_failed",
        "The generation plan is missing. Retry the generation.",
        502,
        true,
      );
    }
    if (job.cancel_requested === true) {
      await markOutputCancelled(outputId);
      return;
    }

    const style = requestedStyle === "ai_recommended"
      ? plan.style
      : requestedStyle;
    const prompt = buildFinalPrompt(plan, index, style, ratio, styleDetail);
    const seed = hashSeed(outputId);
    const providerImage = await requestImage(
      {
        model: config.imageModel,
        prompt,
        negativePrompt: plan.negative_prompt,
        imageSize: size,
        seed,
      },
      {
        apiKey: config.siliconFlowKey,
        timeoutMs: config.providerTimeoutMs,
      },
    );

    await db
      .from("generation_outputs")
      .update({ status: "saving", updated_at: nowIso() })
      .eq("id", outputId)
      .eq("status", "generating");

    const downloaded = await downloadImage(providerImage, {
      timeoutMs: config.providerTimeoutMs,
    });
    const imageId = outputId;
    const storagePath = buildGeneratedPath({
      uid,
      projectId,
      imageId,
      extension: downloaded.extension,
    });
    const { error: uploadError } = await db.storage
      .from(config.bucket)
      .upload(
        storagePath,
        new Blob([new Uint8Array(downloaded.bytes)], {
          type: downloaded.mimeType,
        }),
        { contentType: downloaded.mimeType, upsert: true },
      );
    if (uploadError) {
      throw new AppError(
        "storage_failed",
        "The generated image could not be saved.",
        500,
        true,
      );
    }

    const dimensions =
      readImageDimensions(downloaded.bytes) ??
      requestedDimensions(size);
    const { error: imageError } = await db.from("project_images").upsert(
      {
        id: imageId,
        project_id: projectId,
        firebase_uid: uid,
        kind: "generated",
        category: null,
        storage_path: storagePath,
        mime_type: downloaded.mimeType,
        size_bytes: downloaded.bytes.length,
        width: dimensions.width,
        height: dimensions.height,
        original_name: `stillcraft-${jobId.slice(0, 8)}-v${index}.${downloaded.extension}`,
        parent_image_id: null,
      },
      { onConflict: "id" },
    );
    if (imageError) {
      throw new AppError(
        "storage_failed",
        "The generated image metadata could not be saved.",
        500,
        true,
      );
    }

    // The first completed variation becomes the cover only when the project
    // does not already have one. Never overwrite a creator's chosen cover.
    await db
      .from("projects")
      .update({
        cover_image_path: storagePath,
        status: "generated",
        updated_at: nowIso(),
      })
      .eq("id", projectId)
      .eq("firebase_uid", uid)
      .is("cover_image_path", null);
    await db
      .from("projects")
      .update({ status: "generated", updated_at: nowIso() })
      .eq("id", projectId)
      .eq("firebase_uid", uid);

    await db
      .from("generation_outputs")
      .update({
        status: "completed",
        image_id: imageId,
        finished_at: nowIso(),
        updated_at: nowIso(),
        error_code: null,
        error_message: null,
      })
      .eq("id", outputId);
  } catch (error) {
    const safe =
      error instanceof AppError
        ? error
        : new AppError(
            "unknown",
            "This variation failed. Retry it.",
            500,
            true,
          );
    await db
      .from("generation_outputs")
      .update({
        status: "failed",
        error_code: safe.code,
        error_message: safe.userMessage,
        finished_at: nowIso(),
        updated_at: nowIso(),
      })
      .eq("id", outputId);
  } finally {
    await refreshCounts(jobId);
  }
}

async function markOutputCancelled(outputId: string): Promise<void> {
  await serviceClient()
    .from("generation_outputs")
    .update({
      status: "cancelled",
      finished_at: nowIso(),
      updated_at: nowIso(),
    })
    .eq("id", outputId);
}

function hashSeed(value: string): number {
  let hash = 2166136261;
  for (let i = 0; i < value.length; i++) {
    hash ^= value.charCodeAt(i);
    hash = Math.imul(hash, 16777619);
  }
  return Math.abs(hash) % 999_999_999;
}

async function refreshCounts(jobId: string): Promise<void> {
  const db = serviceClient();
  const { data } = await db
    .from("generation_outputs")
    .select("status")
    .eq("job_id", jobId);
  const rows = (data ?? []) as Row[];
  const completed = rows.filter((row) => row.status === "completed").length;
  const failed = rows.filter((row) => row.status === "failed").length;
  await db
    .from("generation_jobs")
    .update({
      completed_count: completed,
      failed_count: failed,
      updated_at: nowIso(),
    })
    .eq("id", jobId);
}

async function finalizeJob(jobId: string): Promise<void> {
  const db = serviceClient();
  const { data: jobData } = await db
    .from("generation_jobs")
    .select("*")
    .eq("id", jobId)
    .maybeSingle();
  const job = jobData as Row | null;
  if (!job || TERMINAL_STATUSES.includes(asString(job.status))) return;

  const { data: outputData } = await db
    .from("generation_outputs")
    .select("status, error_code, error_message, variation_index")
    .eq("job_id", jobId)
    .order("variation_index", { ascending: true });
  const rows = (outputData ?? []) as Row[];
  const completed = rows.filter((row) => row.status === "completed").length;
  const failed = rows.filter((row) => row.status === "failed").length;
  const cancelled = rows.filter((row) => row.status === "cancelled").length;
  const requested = Number(job.requested_count ?? 1);
  const cancelRequested = job.cancel_requested === true;

  let status = "failed";
  let errorCode: string | null = "generation_failed";
  let errorMessage: string | null = "Generation failed. Try again.";

  if (completed >= requested) {
    status = "completed";
    errorCode = null;
    errorMessage = null;
  } else if (cancelRequested && completed === 0) {
    status = "cancelled";
    errorCode = "cancelled";
    errorMessage = "Generation was cancelled.";
  } else if (completed > 0) {
    status = "partially_completed";
    errorCode = "partial";
    errorMessage = `${completed} of ${requested} ${
      requested === 1 ? "image was" : "images were"
    } created. Retry the failed variations.`;
  } else if (cancelled > 0 && failed === 0) {
    status = "cancelled";
    errorCode = "cancelled";
    errorMessage = "Generation was cancelled.";
  } else {
    const firstFailure = rows.find((row) => row.status === "failed");
    if (firstFailure) {
      errorCode = asString(firstFailure.error_code, "generation_failed");
      errorMessage = asString(
        firstFailure.error_message,
        "Generation failed. Try again.",
      );
    }
  }

  await db
    .from("generation_jobs")
    .update({
      status,
      completed_count: completed,
      failed_count: failed,
      error_code: errorCode,
      error_message: errorMessage,
      finished_at: nowIso(),
      updated_at: nowIso(),
    })
    .eq("id", jobId);

  if (completed > 0 && asString(job.job_type) === "generate") {
    await db
      .from("projects")
      .update({ status: "generated", updated_at: nowIso() })
      .eq("id", asString(job.project_id))
      .eq("firebase_uid", asString(job.firebase_uid));
  }

  try {
    const costs = await creditCosts();
    const credits = asString(job.job_type) === "edit"
      ? costs.edit
      : costs.generation;
    const uid = asString(job.firebase_uid);
    const attempt = Number(job.billing_attempt ?? 0);
    const { count: totalOutputs } = await db
      .from("generation_outputs")
      .select("id", { count: "exact", head: true })
      .eq("job_id", jobId);
    if (!totalOutputs) {
      // Nothing was ever produced. The whole request is refunded once per
      // billing attempt; repeating the refund is idempotent.
      await refundUnstartedJob(
        uid,
        jobId,
        attempt,
        asString(job.job_type) === "edit"
          ? credits
          : Number(job.requested_count ?? 1) * credits,
        "Credits refunded because no variation was started",
      );
    } else {
      await refundFailedOutputs(
        uid,
        jobId,
        credits,
        "Credits refunded for variations that failed or were cancelled",
      );
    }
  } catch (refundError) {
    console.error("generation refund failed", refundError);
  }
}

// ---------------------------------------------------------------------------
// Editing execution
// ---------------------------------------------------------------------------

async function runEditJob(jobId: string): Promise<void> {
  const db = serviceClient();
  const { data } = await db
    .from("generation_jobs")
    .select("*")
    .eq("id", jobId)
    .maybeSingle();
  const job = data as Row | null;
  if (!job || asString(job.job_type) !== "edit") return;
  if (TERMINAL_STATUSES.includes(asString(job.status))) return;
  if (job.cancel_requested === true) {
    await finalizeJob(jobId);
    return;
  }

  await db
    .from("generation_jobs")
    .update({ status: "generating", started_at: nowIso(), updated_at: nowIso() })
    .eq("id", jobId)
    .in("status", ["queued", "preparing", "generating"]);

  await processOutputs(jobId);
  await finalizeJob(jobId);
}

async function processEditOutput(job: Row, output: Row): Promise<void> {
  const db = serviceClient();
  const jobId = asString(job.id);
  const claimed = await claimOutput(asString(output.id));
  if (!claimed) return;

  const uid = asString(job.firebase_uid);
  const projectId = asString(job.project_id);
  const outputId = asString(output.id);
  const request = requestOf(job);
  const parentImageId = asString(
    output.parent_image_id ?? request.parent_image_id,
  );
  const instruction = asString(
    output.edit_instruction ?? request.instruction,
  );
  const mode = asString(request.mode, "whole_image");
  const maskPath = asString(output.mask_path ?? request.mask_path);
  const replacementPath = asString(
    output.replacement_path ?? request.replacement_path,
  );
  const editId = `${jobId}-edit`;

  try {
    if (mode === "region" && !editCapabilities(config.editModel).supportsMask) {
      throw capabilityUnavailable(
        maskMessage(config.editModel),
      );
    }

    const { data: parentData, error: parentError } = await db
      .from("project_images")
      .select("*")
      .eq("id", parentImageId)
      .eq("firebase_uid", uid)
      .eq("project_id", projectId)
      .maybeSingle();
    if (parentError && parentError.code !== "PGRST116") throw parentError;
    const parent = parentData as Row | null;
    if (!parent) {
      throw new AppError("not_found", "The source image no longer exists.", 404);
    }

    const { data: parentBlob, error: parentDownloadError } = await db.storage
      .from(config.bucket)
      .download(asString(parent.storage_path));
    if (parentDownloadError || !parentBlob) {
      throw new AppError(
        "storage_failed",
        "The source image could not be loaded.",
        500,
        true,
      );
    }
    const parentBytes = new Uint8Array(await parentBlob.arrayBuffer());
    const parentMime =
      sniffImageMime(parentBytes) || asString(parent.mime_type, "image/jpeg");

    let replacementDataUrl: string | undefined;
    if (replacementPath) {
      const { data: replacementBlob } = await db.storage
        .from(config.bucket)
        .download(replacementPath);
      if (replacementBlob) {
        const bytes = new Uint8Array(await replacementBlob.arrayBuffer());
        const mime = sniffImageMime(bytes) ?? "image/jpeg";
        replacementDataUrl = toDataUrl(bytes, mime);
      }
    }

    const prompt = [
      "Edit the supplied YouTube thumbnail.",
      instruction.trim(),
      replacementDataUrl
        ? "Use the second supplied image only as the replacement reference described in the instruction."
        : "",
      "Preserve the subject's recognizable identity, the overall composition and the original aspect ratio unless the instruction explicitly changes them.",
      "Do not add text, letters, logos or watermarks unless the instruction asks for text.",
    ]
      .filter(Boolean)
      .join(" ");

    const providerImage = await requestImage(
      {
        model: config.editModel,
        prompt,
        image: toDataUrl(parentBytes, parentMime),
        image2: replacementDataUrl,
        seed: hashSeed(outputId),
      },
      {
        apiKey: config.siliconFlowKey,
        timeoutMs: config.providerTimeoutMs,
      },
    );

    await db
      .from("generation_outputs")
      .update({ status: "saving", updated_at: nowIso() })
      .eq("id", outputId)
      .eq("status", "generating");

    const downloaded = await downloadImage(providerImage, {
      timeoutMs: config.providerTimeoutMs,
    });
    const storagePath = buildGeneratedPath({
      uid,
      projectId,
      imageId: outputId,
      extension: downloaded.extension,
    });
    const { error: uploadError } = await db.storage
      .from(config.bucket)
      .upload(
        storagePath,
        new Blob([new Uint8Array(downloaded.bytes)], {
          type: downloaded.mimeType,
        }),
        { contentType: downloaded.mimeType, upsert: true },
      );
    if (uploadError) {
      throw new AppError(
        "storage_failed",
        "The edited image could not be saved.",
        500,
        true,
      );
    }

    const dimensions =
      readImageDimensions(downloaded.bytes) ??
      {
        width: Number(parent.width ?? 0) || null,
        height: Number(parent.height ?? 0) || null,
      };
    const { error: imageError } = await db.from("project_images").upsert(
      {
        id: outputId,
        project_id: projectId,
        firebase_uid: uid,
        kind: "generated",
        category: null,
        storage_path: storagePath,
        mime_type: downloaded.mimeType,
        size_bytes: downloaded.bytes.length,
        width: dimensions.width,
        height: dimensions.height,
        original_name: `stillcraft-edit-${jobId.slice(0, 8)}.${downloaded.extension}`,
        parent_image_id: parentImageId,
      },
      { onConflict: "id" },
    );
    if (imageError) {
      throw new AppError(
        "storage_failed",
        "The edited image metadata could not be saved.",
        500,
        true,
      );
    }

    await db.from("image_edits").upsert(
      {
        id: editId,
        firebase_uid: uid,
        project_id: projectId,
        parent_image_id: parentImageId,
        result_image_id: outputId,
        job_id: jobId,
        instruction,
        mode,
        mask_path: maskPath || null,
        replacement_path: replacementPath || null,
        provider: "siliconflow",
        model: config.editModel,
        status: "completed",
        completed_at: nowIso(),
        error_code: null,
        error_message: null,
      },
      { onConflict: "id" },
    );

    await db
      .from("generation_outputs")
      .update({
        status: "completed",
        image_id: outputId,
        finished_at: nowIso(),
        updated_at: nowIso(),
        error_code: null,
        error_message: null,
      })
      .eq("id", outputId);
  } catch (error) {
    const safe =
      error instanceof AppError
        ? error
        : new AppError(
            "unknown",
            "The edit failed. Retry it.",
            500,
            true,
          );
    await db
      .from("generation_outputs")
      .update({
        status: "failed",
        error_code: safe.code,
        error_message: safe.userMessage,
        finished_at: nowIso(),
        updated_at: nowIso(),
      })
      .eq("id", outputId);
    await db.from("image_edits").upsert(
      {
        id: editId,
        firebase_uid: uid,
        project_id: projectId,
        parent_image_id: parentImageId,
        result_image_id: null,
        job_id: jobId,
        instruction,
        mode,
        mask_path: maskPath || null,
        replacement_path: replacementPath || null,
        provider: "siliconflow",
        model: config.editModel,
        status: "failed",
        error_code: safe.code,
        error_message: safe.userMessage,
        completed_at: nowIso(),
      },
      { onConflict: "id" },
    );
  } finally {
    await refreshCounts(jobId);
  }
}

// ---------------------------------------------------------------------------
// Actions
// ---------------------------------------------------------------------------

export async function resumeJob(uid: string, jobId: string): Promise<Row> {
  const job = await loadOwnedJob(uid, jobId);
  if (TERMINAL_STATUSES.includes(asString(job.status))) {
    return loadJobView(uid, jobId);
  }
  if (job.cancel_requested === true) {
    await finalizeJob(jobId);
    return loadJobView(uid, jobId);
  }

  const db = serviceClient();
  const staleBefore = new Date(
    Date.now() - config.staleOutputMinutes * 60_000,
  ).toISOString();
  await db
    .from("generation_outputs")
    .update({
      status: "queued",
      started_at: null,
      updated_at: nowIso(),
    })
    .eq("job_id", jobId)
    .eq("status", "generating")
    .lt("started_at", staleBefore);

  const { count } = await db
    .from("generation_outputs")
    .select("id", { count: "exact", head: true })
    .eq("job_id", jobId);

  if (asString(job.job_type) === "edit") {
    dispatch(() => runEditJob(jobId));
  } else if (!count) {
    dispatch(() => runGenerationJob(jobId));
  } else {
    dispatch(async () => {
      await setJobStatus(jobId, "generating");
      await processOutputs(jobId);
      await finalizeJob(jobId);
    });
  }
  return loadJobView(uid, jobId);
}

export async function retryJob(
  uid: string,
  jobId: string,
  outputId?: string,
): Promise<Row> {
  const job = await loadOwnedJob(uid, jobId);
  if (asString(job.status) === "completed") {
    return loadJobView(uid, jobId);
  }
  const db = serviceClient();
  const costs = await creditCosts();
  const perOutput = asString(job.job_type) === "edit"
    ? costs.edit
    : costs.generation;

  let readQuery = db
    .from("generation_outputs")
    .select("id, status, attempt_count")
    .eq("job_id", jobId)
    .eq("firebase_uid", uid);
  readQuery = outputId
    ? readQuery.eq("id", requireId(outputId, "output"))
    : readQuery.in("status", ["failed", "cancelled"]);
  const { data: retryData, error: retryError } = await readQuery;
  if (retryError) {
    throw new AppError("unknown", "The retry could not be prepared.", 500, true);
  }
  const retryRows = (retryData ?? []) as Row[];
  const { count: totalOutputs } = await db
    .from("generation_outputs")
    .select("id", { count: "exact", head: true })
    .eq("job_id", jobId);

  const retryPlan: Array<{ id: string; attempt: number }> = retryRows.map(
    (row) => ({
      id: asString(row.id),
      attempt: Number(row.attempt_count ?? 0) + 1,
    }),
  );
  // A job that failed before any variation existed had its full charge
  // refunded. Retrying it therefore charges the whole request again.
  const jobOnlyRetry = retryPlan.length === 0 && !totalOutputs;
  const jobAttempt = Number(job.billing_attempt ?? 0) + 1;
  const jobRetryCredits = jobOnlyRetry
    ? Number(job.requested_count ?? 1) * perOutput
    : 0;
  const totalCredits = retryPlan.length * perOutput + jobRetryCredits;

  // Preflight the balance so a retry either starts fully paid or not at all.
  if (totalCredits > 0) {
    const balance = await creditBalance(uid);
    if (balance < totalCredits) throw insufficientCredits();
  }

  const charged: Array<
    { kind: "output"; id: string; attempt: number } | {
      kind: "job";
      attempt: number;
    }
  > = [];
  try {
    for (const item of retryPlan) {
      await chargeOutputRetry(
        uid,
        jobId,
        item.id,
        item.attempt,
        perOutput,
      );
      charged.push({ kind: "output", id: item.id, attempt: item.attempt });
    }
    if (jobOnlyRetry) {
      await chargeJobRetry(uid, jobId, jobAttempt, jobRetryCredits);
      charged.push({ kind: "job", attempt: jobAttempt });
      await db
        .from("generation_jobs")
        .update({ billing_attempt: jobAttempt })
        .eq("id", jobId)
        .eq("firebase_uid", uid);
    }
  } catch (chargeError) {
    for (const item of charged.reverse()) {
      if (item.kind === "output") {
        await reverseOutputRetry(
          uid,
          jobId,
          item.id,
          item.attempt,
          perOutput,
          "Retry could not be started",
        ).catch((rollbackError) =>
          console.error("retry rollback failed", rollbackError)
        );
      } else {
        await reverseJobRetry(
          uid,
          jobId,
          item.attempt,
          jobRetryCredits,
          "Retry could not be started",
        ).catch((rollbackError) =>
          console.error("retry rollback failed", rollbackError)
        );
      }
    }
    throw chargeError instanceof AppError
      ? chargeError
      : new AppError("unknown", "The retry could not be started.", 500, true);
  }

  for (const item of retryPlan) {
    await db
      .from("generation_outputs")
      .update({
        status: "queued",
        error_code: null,
        error_message: null,
        started_at: null,
        finished_at: null,
        attempt_count: item.attempt,
        updated_at: nowIso(),
      })
      .eq("id", item.id)
      .eq("job_id", jobId)
      .eq("firebase_uid", uid);
  }

  await db
    .from("generation_jobs")
    .update({
      status: "preparing",
      error_code: null,
      error_message: null,
      cancel_requested: false,
      finished_at: null,
      updated_at: nowIso(),
    })
    .eq("id", jobId)
    .eq("firebase_uid", uid);

  if (asString(job.job_type) === "edit") {
    dispatch(() => runEditJob(jobId));
  } else {
    const { count } = await db
      .from("generation_outputs")
      .select("id", { count: "exact", head: true })
      .eq("job_id", jobId);
    if (!count) {
      dispatch(() => runGenerationJob(jobId));
    } else {
      dispatch(async () => {
        await processOutputs(jobId);
        await finalizeJob(jobId);
      });
    }
  }
  return loadJobView(uid, jobId);
}

export async function cancelJob(uid: string, jobId: string): Promise<Row> {
  const job = await loadOwnedJob(uid, jobId);
  if (TERMINAL_STATUSES.includes(asString(job.status))) {
    return loadJobView(uid, jobId);
  }
  const db = serviceClient();
  await db
    .from("generation_outputs")
    .update({
      status: "cancelled",
      finished_at: nowIso(),
      updated_at: nowIso(),
    })
    .eq("job_id", jobId)
    .eq("status", "queued");
  await db
    .from("generation_jobs")
    .update({
      cancel_requested: true,
      updated_at: nowIso(),
    })
    .eq("id", jobId)
    .eq("firebase_uid", uid);

  if (["queued", "preparing"].includes(asString(job.status))) {
    await db
      .from("generation_jobs")
      .update({
        status: "cancelled",
        error_code: "cancelled",
        error_message: "Generation was cancelled.",
        finished_at: nowIso(),
        updated_at: nowIso(),
      })
      .eq("id", jobId)
      .eq("firebase_uid", uid);
  }

  try {
    const costs = await creditCosts();
    const credits = asString(job.job_type) === "edit"
      ? costs.edit
      : costs.generation;
    const { count: totalOutputs } = await db
      .from("generation_outputs")
      .select("id", { count: "exact", head: true })
      .eq("job_id", jobId);
    if (!totalOutputs) {
      await refundUnstartedJob(
        uid,
        jobId,
        Number(job.billing_attempt ?? 0),
        asString(job.job_type) === "edit"
          ? credits
          : Number(job.requested_count ?? 1) * credits,
        "Credits refunded for a cancelled request",
      );
    } else {
      await refundFailedOutputs(
        uid,
        jobId,
        credits,
        "Credits refunded for cancelled variations",
      );
    }
  } catch (refundError) {
    console.error("cancellation refund failed", refundError);
  }
  return loadJobView(uid, jobId);
}

export async function keepEdit(uid: string, editId: string): Promise<Row> {
  const id = requireId(editId, "edit");
  const db = serviceClient();
  const { data, error } = await db
    .from("image_edits")
    .select("*")
    .eq("id", id)
    .eq("firebase_uid", uid)
    .maybeSingle();
  if (error && error.code !== "PGRST116") {
    throw new AppError("unknown", "The edit could not be loaded.", 500, true);
  }
  const edit = data as Row | null;
  if (!edit || asString(edit.status) !== "completed") {
    throw new AppError("not_found", "This completed edit is not available.", 404);
  }
  const resultId = asString(edit.result_image_id);
  if (!resultId) {
    throw new AppError("not_found", "The edited image is not available.", 404);
  }
  const { data: image } = await db
    .from("project_images")
    .select("id, project_id, firebase_uid, storage_path")
    .eq("id", resultId)
    .eq("firebase_uid", uid)
    .maybeSingle();
  const result = image as Row | null;
  if (!result) {
    throw new AppError("not_found", "The edited image is not available.", 404);
  }

  await db
    .from("projects")
    .update({
      cover_image_path: asString(result.storage_path),
      status: "generated",
      updated_at: nowIso(),
    })
    .eq("id", asString(result.project_id))
    .eq("firebase_uid", uid);
  await db
    .from("image_edits")
    .update({ kept_at: nowIso() })
    .eq("id", id)
    .eq("firebase_uid", uid);

  return {
    ok: true,
    projectId: asString(result.project_id),
    imageId: resultId,
    storagePath: asString(result.storage_path),
  };
}
