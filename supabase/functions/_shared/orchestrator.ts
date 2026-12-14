import { AppError, toSafeFailure } from "./errors.ts";
import {
  ASPECT_RATIOS,
  type AspectRatio,
  type ImageCapabilities,
  type StyleMode,
  STYLE_NAMES,
  styleCatalogText,
  styleInstruction,
} from "./capabilities.ts";
import {
  buildFinalPrompt,
  THUMBNAIL_PLAN_SCHEMA,
  validateThumbnailPlan,
  type ThumbnailPlan,
} from "./prompt.ts";

export interface OrchestrationProject {
  title: string;
  description: string;
  keywords: string[];
  thumbnailDescription: string;
  style: StyleMode;
  styleDetail?: string;
  aspectRatio: AspectRatio;
}

export interface OrchestrationReference {
  index: number;
  category: string;
  mimeType: string;
  dataUrl: string;
}

export interface OrchestrationInput {
  model: string;
  project: OrchestrationProject;
  requestedCount: number;
  references: OrchestrationReference[];
  capabilities: ImageCapabilities;
}

const SYSTEM_PROMPT = `You are StillCraft's thumbnail art director. You turn a creator's video context into a precise, structured image-generation plan for a separate image model.

Rules:
- Interpret the video title, description, keywords and the creator's thumbnail idea. Do not simply repeat the user's words.
- Design a YouTube thumbnail: one clear focal subject, strong visual hierarchy, readable at small sizes, deliberate negative space, specific lighting and camera perspective.
- Do not add generic adjective piles. Every field must make a visual decision.
- Do not add text to the image unless the creator explicitly asked for text. A thumbnail without text is valid. If text is requested, use the creator's exact words and a short placement instruction.
- Reference images are supplied only when they exist. Never invent a reference. Never claim an image was uploaded when the list is empty.
- When a character reference exists, preserve recognizable facial identity, hair, build and relevant clothing in the plan. When a background or object reference exists, describe how it should be used. Use the reference index that matches the supplied order (1-based). Use 0 for "no identity reference".
- The image provider does not receive masks. Do not promise inpainting or region replacement.
- The provider produces exactly one image per request. Return exactly the requested number of distinct variations.
- Each variation must be a complete standalone prompt of 40-1200 characters, and each must differ in a meaningful visual decision (angle, moment, framing or emphasis), not just adjectives.
- Aspect ratio is fixed by the app. Compose for it; do not request a different ratio.
- Set plan.style to exactly one of the 24 supported style ids. Echo the app's selection when one is fixed; when it is ai_recommended, choose the single best id for this video and justify it through the visual plan.
- Avoid readable text, logos or watermarks unless text_overlay.enabled is true.
- Return only the structured JSON object requested by the schema.`;

export function userText(input: OrchestrationInput): string {
  const p = input.project;
  const detail = (p.styleDetail ?? "").trim();
  const styleLine = p.style === "ai_recommended"
    ? "Selected style: AI recommended. Choose exactly one id from the 24-style library below that best serves this video, and set plan.style to it."
    : p.style === "custom"
    ? `Selected style: Custom. The creator's direction is: ${detail || "(not specified)"}. Follow it exactly; use the closest library style only as a secondary reference.`
    : `Selected style: ${p.style} — ${STYLE_NAMES[p.style]}: ${
      styleInstruction(p.style)
    } Set plan.style to "${p.style}".`;
  const catalog = p.style === "ai_recommended"
    ? `24-style library (id — name: definition):\n${styleCatalogText()}`
    : "";
  const lines = [
    `Video title: ${p.title.trim() || "(not provided)"}`,
    p.description.trim() ? `Video description: ${p.description.trim()}` : "",
    p.keywords.length > 0 ? `Keywords: ${p.keywords.join(", ")}` : "",
    p.thumbnailDescription.trim()
      ? `Creator's thumbnail idea: ${p.thumbnailDescription.trim()}`
      : "Creator's thumbnail idea: not specified; propose the strongest composition for this video.",
    styleLine,
    catalog,
    `Aspect ratio: ${p.aspectRatio}`,
    `Requested variations: ${input.requestedCount}`,
    `Image provider: ${input.capabilities.model}`,
    `Provider supports negative prompt: ${input.capabilities.supportsNegativePrompt}`,
    `Provider supports reference images directly: ${input.capabilities.supportsReferenceImages}`,
    `Provider supports masked inpainting: ${input.capabilities.supportsMask}`,
    `Supported provider ratios: ${ASPECT_RATIOS.join(", ")}`,
    input.references.length > 0
      ? `Supplied references (in order): ${input.references
          .map((ref) => `${ref.index}=${ref.category}`)
          .join(", ")}. Use only these indices.`
      : "No reference images were supplied. reference_usage must be an empty array and identity_reference_index must be 0.",
    "Return a plan whose variations array has exactly the requested length.",
  ];
  return lines.filter((line) => line.length > 0).join("\n");
}

export function buildOrchestrationRequest(input: OrchestrationInput): Record<
  string,
  unknown
> {
  const content: Array<Record<string, unknown>> = [
    { type: "text", text: userText(input) },
  ];
  for (const ref of input.references) {
    content.push({
      type: "text",
      text: `Reference ${ref.index}: ${ref.category}. Use only for the role described by the creator.`,
    });
    content.push({
      type: "image_url",
      image_url: { url: ref.dataUrl },
    });
  }

  return {
    model: input.model,
    messages: [
      { role: "system", content: SYSTEM_PROMPT },
      { role: "user", content },
    ],
    temperature: 0.6,
    max_tokens: 4096,
    response_format: {
      type: "json_schema",
      json_schema: {
        name: "stillcraft_thumbnail_plan",
        strict: true,
        schema: THUMBNAIL_PLAN_SCHEMA,
      },
    },
    provider: { require_parameters: true },
  };
}

function extractContent(payload: unknown): string {
  const root = payload as Record<string, unknown>;
  const choices = root?.choices;
  if (!Array.isArray(choices) || choices.length === 0) {
    throw new AppError(
      "orchestration_failed",
      "The prompt planner returned no result. Try again.",
      502,
      true,
    );
  }
  const message = (choices[0] as Record<string, unknown>)?.message as
    | Record<string, unknown>
    | undefined;
  const content = message?.content;
  if (typeof content === "string") return content;
  if (Array.isArray(content)) {
    return content
      .map((part) => {
        const entry = part as Record<string, unknown>;
        return typeof entry?.text === "string" ? entry.text : "";
      })
      .join("\n");
  }
  throw new AppError(
    "orchestration_failed",
    "The prompt planner returned an unreadable result. Try again.",
    502,
    true,
  );
}

function parseJsonContent(content: string): unknown {
  const cleaned = content
    .replace(/^```(?:json)?\s*/i, "")
    .replace(/\s*```$/i, "")
    .trim();
  const start = cleaned.indexOf("{");
  const end = cleaned.lastIndexOf("}");
  if (start < 0 || end <= start) {
    throw new AppError(
      "orchestration_failed",
      "The prompt planner returned an invalid plan. Try again.",
      502,
      true,
    );
  }
  try {
    return JSON.parse(cleaned.slice(start, end + 1));
  } catch {
    throw new AppError(
      "orchestration_failed",
      "The prompt planner returned an invalid plan. Try again.",
      502,
      true,
    );
  }
}

export function parseOrchestrationResponse(
  payload: unknown,
  expected: { variationCount: number; referenceCount: number },
): ThumbnailPlan {
  return validateThumbnailPlan(
    parseJsonContent(extractContent(payload)),
    expected,
  );
}

export async function orchestrate(
  input: OrchestrationInput,
  options: { apiKey: string; timeoutMs: number },
): Promise<ThumbnailPlan> {
  let response: Response;
  try {
    response = await fetch("https://openrouter.ai/api/v1/chat/completions", {
      method: "POST",
      headers: {
        Authorization: `Bearer ${options.apiKey}`,
        "Content-Type": "application/json",
        "HTTP-Referer": "https://stillcraft.app",
        "X-Title": "StillCraft",
      },
      body: JSON.stringify(buildOrchestrationRequest(input)),
      signal: AbortSignal.timeout(options.timeoutMs),
    });
  } catch (error) {
    const safe = toSafeFailure(error);
    throw new AppError(
      "provider_timeout",
      "Prompt planning timed out. Retry the generation.",
      504,
      true,
    );
  }

  if (!response.ok) {
    if (response.status === 429) {
      throw new AppError(
        "rate_limited",
        "The prompt planner is rate limited. Wait a moment and retry.",
        429,
        true,
      );
    }
    throw new AppError(
      "orchestration_failed",
      "Prompt planning failed. Retry the generation.",
      502,
      true,
    );
  }

  let payload: unknown;
  try {
    payload = await response.json();
  } catch {
    throw new AppError(
      "orchestration_failed",
      "The prompt planner returned an invalid response. Retry.",
      502,
      true,
    );
  }

  return parseOrchestrationResponse(payload, {
    variationCount: input.requestedCount,
    referenceCount: input.references.length,
  });
}

export { buildFinalPrompt };
