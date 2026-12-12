/**
 * Server configuration. All values are Edge Function secrets; none are ever
 * shipped in the Flutter app.
 *
 * Verified defaults (checked 2026-12-10):
 * - SiliconFlow image endpoint: POST https://api.siliconflow.cn/v1/images/generations
 * - Qwen/Qwen-Image documented sizes include 1664x928, 1328x1328, 928x1664,
 *   1472x1140 and 1140x1472.
 * - Qwen/Qwen-Image-Edit-2509 accepts `image`, `image2` and `image3`.
 * - The documented endpoint has no mask or batch parameter.
 */

function required(name: string): string {
  const value = Deno.env.get(name)?.trim() ?? "";
  if (!value) {
    throw new Error(`Missing required Edge Function secret: ${name}`);
  }
  return value;
}

function optional(name: string, fallback: string): string {
  const value = Deno.env.get(name)?.trim() ?? "";
  return value.length > 0 ? value : fallback;
}

export const config = {
  get supabaseUrl(): string {
    return required("SUPABASE_URL");
  },
  get serviceRoleKey(): string {
    return required("SUPABASE_SERVICE_ROLE_KEY");
  },
  get firebaseProjectId(): string {
    return required("FIREBASE_PROJECT_ID");
  },
  get openRouterKey(): string {
    return required("OPENROUTER_API_KEY");
  },
  get openRouterModel(): string {
    return optional("OPENROUTER_MODEL", "nvidia/nemotron-3.5-super-vl");
  },
  get siliconFlowKey(): string {
    return required("SILICONFLOW_API_KEY");
  },
  /** Text-to-image model used for new thumbnails. */
  get imageModel(): string {
    return optional("SILICONFLOW_IMAGE_MODEL", "Qwen/Qwen-Image");
  },
  /** Image-edit model used when the user edits a thumbnail. */
  get editModel(): string {
    return optional(
      "SILICONFLOW_EDIT_MODEL",
      "Qwen/Qwen-Image-Edit-2509",
    );
  },
  get bucket(): string {
    return optional("PROJECT_MEDIA_BUCKET", "project-media");
  },
  get signedUrlSeconds(): number {
    return Number(optional("SIGNED_URL_SECONDS", "900"));
  },
  get maxReferenceImages(): number {
    return Math.min(Number(optional("MAX_REFERENCE_IMAGES", "4")), 6);
  },
  get providerTimeoutMs(): number {
    return Number(optional("PROVIDER_TIMEOUT_MS", "180000"));
  },
  get orchestrationTimeoutMs(): number {
    return Number(optional("ORCHESTRATION_TIMEOUT_MS", "90000"));
  },
  get workerConcurrency(): number {
    return Math.max(1, Math.min(Number(optional("WORKER_CONCURRENCY", "2")), 5));
  },
  get staleOutputMinutes(): number {
    return Math.max(5, Number(optional("STALE_OUTPUT_MINUTES", "12")));
  },
};

export function assertConfigured(): void {
  // Accessing each getter throws when a secret is missing.
  void config.supabaseUrl;
  void config.serviceRoleKey;
  void config.firebaseProjectId;
  void config.openRouterKey;
  void config.siliconFlowKey;
}

/** Billing only needs Supabase and Firebase; AI keys are not required. */
export function assertBillingConfigured(): void {
  void config.supabaseUrl;
  void config.serviceRoleKey;
  void config.firebaseProjectId;
}
