import { validationError } from "./errors.ts";
import type { AspectRatio, Style, StyleMode } from "./capabilities.ts";
import { STYLE_IDS, styleInstruction } from "./capabilities.ts";

export interface ThumbnailPlan {
  /** The style the planner chose or confirmed from the 24-style library. */
  style: Style;
  subject: {
    description: string;
    key_features: string[];
    identity_reference_index: number;
  };
  composition: {
    framing: string;
    subject_position: string;
    visual_hierarchy: string;
    negative_space: string;
  };
  environment: { foreground: string; background: string };
  lighting: string;
  camera: string;
  color: string;
  mood: string;
  text_overlay: { enabled: boolean; text: string; placement: string };
  reference_usage: Array<{
    reference_index: number;
    category: string;
    use: string;
  }>;
  variations: Array<{ prompt: string; difference: string }>;
  negative_prompt: string;
}

const stringArray = {
  type: "array",
  items: { type: "string" },
} as const;

const object = (properties: Record<string, unknown>) =>
  ({
    type: "object",
    additionalProperties: false,
    required: Object.keys(properties),
    properties,
  }) as const;

export const THUMBNAIL_PLAN_SCHEMA = object({
  subject: object({
    description: { type: "string" },
    key_features: stringArray,
    identity_reference_index: { type: "integer" },
  }),
  composition: object({
    framing: { type: "string" },
    subject_position: { type: "string" },
    visual_hierarchy: { type: "string" },
    negative_space: { type: "string" },
  }),
  environment: object({
    foreground: { type: "string" },
    background: { type: "string" },
  }),
  lighting: { type: "string" },
  camera: { type: "string" },
  color: { type: "string" },
  mood: { type: "string" },
  text_overlay: object({
    enabled: { type: "boolean" },
    text: { type: "string" },
    placement: { type: "string" },
  }),
  reference_usage: {
    type: "array",
    items: object({
      reference_index: { type: "integer" },
      category: {
        type: "string",
        enum: ["character", "background", "object", "other"],
      },
      use: { type: "string" },
    }),
  },
  variations: {
    type: "array",
    minItems: 1,
    maxItems: 5,
    items: object({
      prompt: { type: "string" },
      difference: { type: "string" },
    }),
  },
  negative_prompt: { type: "string" },
  style: { type: "string", enum: STYLE_IDS },
});

type RecordValue = Record<string, unknown>;

function record(value: unknown, label: string): RecordValue {
  if (!value || typeof value !== "object" || Array.isArray(value)) {
    throw validationError(`The orchestration result is missing ${label}.`);
  }
  return value as RecordValue;
}

function text(
  value: unknown,
  label: string,
  min: number,
  max: number,
): string {
  const result = typeof value === "string" ? value.trim() : "";
  if (result.length < min || result.length > max) {
    throw validationError(
      `The orchestration result has an invalid ${label} length.`,
    );
  }
  // Collapse accidental whitespace runs so prompts stay readable.
  return result.replace(/\s+/g, " ");
}

function optionalText(value: unknown, label: string, max: number): string {
  const result = typeof value === "string" ? value.trim() : "";
  if (result.length > max) {
    throw validationError(`The orchestration result has an invalid ${label}.`);
  }
  return result.replace(/\s+/g, " ");
}

function integer(value: unknown, label: string, min: number, max: number): number {
  const result = typeof value === "number" ? value : Number(value);
  if (!Number.isInteger(result) || result < min || result > max) {
    throw validationError(`The orchestration result has an invalid ${label}.`);
  }
  return result;
}

function boolean(value: unknown, label: string): boolean {
  if (typeof value !== "boolean") {
    throw validationError(`The orchestration result has an invalid ${label}.`);
  }
  return value;
}

function strings(
  value: unknown,
  label: string,
  minItems: number,
  maxItems: number,
  maxLength: number,
): string[] {
  if (!Array.isArray(value)) {
    throw validationError(`The orchestration result is missing ${label}.`);
  }
  if (value.length < minItems || value.length > maxItems) {
    throw validationError(`The orchestration result has an invalid ${label}.`);
  }
  return value.map((item, index) =>
    text(item, `${label}[${index}]`, 1, maxLength),
  );
}

/**
 * Strict validation of the text model's structured output. Nothing downstream
 * uses unvalidated model output, and the number of variations must match the
 * user's requested count exactly.
 */
export function validateThumbnailPlan(
  value: unknown,
  expected: { variationCount: number; referenceCount: number },
): ThumbnailPlan {
  const root = record(value, "root");
  const subject = record(root.subject, "subject");
  const composition = record(root.composition, "composition");
  const environment = record(root.environment, "environment");
  const overlay = record(root.text_overlay, "text_overlay");

  const referenceUsageRaw = root.reference_usage;
  if (!Array.isArray(referenceUsageRaw)) {
    throw validationError("The orchestration result is missing reference_usage.");
  }
  const referenceUsage = referenceUsageRaw.map((item, index) => {
    const entry = record(item, `reference_usage[${index}]`);
    const referenceIndex = integer(
      entry.reference_index,
      `reference_usage[${index}].reference_index`,
      0,
      Math.max(expected.referenceCount, 1),
    );
    if (expected.referenceCount === 0 && referenceIndex !== 0) {
      throw validationError(
        "The orchestration result invented a reference image that does not exist.",
      );
    }
    if (expected.referenceCount > 0 && referenceIndex === 0) {
      throw validationError(
        "The orchestration result did not map the supplied reference images.",
      );
    }
    const category = text(entry.category, "reference category", 1, 24);
    if (!["character", "background", "object", "other"].includes(category)) {
      throw validationError("The orchestration result has an invalid category.");
    }
    return {
      reference_index: referenceIndex,
      category,
      use: text(entry.use, "reference use", 3, 300),
    };
  });
  if (referenceUsage.length > expected.referenceCount + 1) {
    throw validationError("The orchestration result used too many references.");
  }

  const variationsRaw = root.variations;
  if (!Array.isArray(variationsRaw)) {
    throw validationError("The orchestration result is missing variations.");
  }
  if (variationsRaw.length !== expected.variationCount) {
    throw validationError(
      `The orchestration result produced ${variationsRaw.length} variations instead of ${expected.variationCount}.`,
    );
  }
  const variations = variationsRaw.map((item, index) => {
    const entry = record(item, `variations[${index}]`);
    return {
      prompt: text(entry.prompt, `variation ${index + 1}`, 40, 1200),
      difference: text(entry.difference, "variation difference", 3, 240),
    };
  });

  const overlayEnabled = boolean(overlay.enabled, "text_overlay.enabled");
  const overlayText = optionalText(overlay.text, "text_overlay.text", 80);
  if (overlayEnabled && overlayText.length === 0) {
    throw validationError(
      "The orchestration result enabled text without supplying the text.",
    );
  }
  const placement = optionalText(
    overlay.placement,
    "text_overlay.placement",
    120,
  );

  const identityIndex = integer(
    subject.identity_reference_index,
    "identity_reference_index",
    0,
    Math.max(expected.referenceCount, 1),
  );
  if (expected.referenceCount === 0 && identityIndex !== 0) {
    throw validationError(
      "The orchestration result invented a character reference that does not exist.",
    );
  }

  return {
    subject: {
      description: text(subject.description, "subject", 8, 500),
      key_features: strings(subject.key_features, "key_features", 0, 6, 120),
      identity_reference_index: identityIndex,
    },
    composition: {
      framing: text(composition.framing, "framing", 3, 200),
      subject_position: text(
        composition.subject_position,
        "subject position",
        3,
        200,
      ),
      visual_hierarchy: text(
        composition.visual_hierarchy,
        "visual hierarchy",
        3,
        240,
      ),
      negative_space: text(
        composition.negative_space,
        "negative space",
        3,
        200,
      ),
    },
    environment: {
      foreground: text(environment.foreground, "foreground", 3, 300),
      background: text(environment.background, "background", 3, 300),
    },
    lighting: text(root.lighting, "lighting", 3, 240),
    camera: text(root.camera, "camera", 3, 200),
    color: text(root.color, "colour treatment", 3, 240),
    mood: text(root.mood, "mood", 3, 160),
    text_overlay: {
      enabled: overlayEnabled,
      text: overlayEnabled ? overlayText : "",
      placement: overlayEnabled ? placement : "",
    },
    reference_usage: referenceUsage,
    variations,
    negative_prompt: optionalText(root.negative_prompt, "negative prompt", 400),
    style: styleChoice(root.style),
  };
}

function styleChoice(value: unknown): Style {
  const text = typeof value === "string" ? value.trim() : "";
  if (!(STYLE_IDS as readonly string[]).includes(text)) {
    throw validationError(
      "The orchestration result chose an unsupported thumbnail style.",
    );
  }
  return text as Style;
}

/** Turns the validated plan and one variation into a specific image prompt. */
export function buildFinalPrompt(
  plan: ThumbnailPlan,
  variationIndex: number,
  style: StyleMode,
  aspectRatio: AspectRatio,
  styleDetail = "",
): string {
  const variation = plan.variations[variationIndex - 1];
  if (!variation) throw validationError("Variation is out of range.");

  const lines = [
    variation.prompt,
    `Primary subject: ${plan.subject.description}`,
    plan.subject.key_features.length > 0
      ? `Specific subject details: ${plan.subject.key_features.join("; ")}`
      : "",
    `Composition: ${plan.composition.framing}; subject ${plan.composition.subject_position}; hierarchy ${plan.composition.visual_hierarchy}; negative space ${plan.composition.negative_space}.`,
    `Foreground: ${plan.environment.foreground}. Background: ${plan.environment.background}.`,
    `Lighting: ${plan.lighting}. Camera: ${plan.camera}. Colour: ${plan.color}. Mood: ${plan.mood}.`,
    styleInstruction(style, styleDetail),
    `Frame for a ${aspectRatio} YouTube thumbnail. Keep the focal subject readable at small sizes with strong separation from the background.`,
    plan.text_overlay.enabled
      ? `Include the exact text "${plan.text_overlay.text}"${plan.text_overlay.placement ? ` at ${plan.text_overlay.placement}` : ""}. Spell it exactly, with no extra words.`
      : "No text, captions, letters, logos or watermarks.",
  ];

  if (plan.reference_usage.length > 0) {
    const usage = plan.reference_usage
      .filter((item) => item.reference_index > 0)
      .map(
        (item) =>
          `${item.category} reference ${item.reference_index}: ${item.use}`,
      );
    if (usage.length > 0) {
      lines.push(`Identity and appearance guidance: ${usage.join("; ")}.`);
    }
  }
  if (plan.negative_prompt) {
    lines.push(`Avoid: ${plan.negative_prompt}.`);
  }

  const prompt = lines.filter((line) => line.trim().length > 0).join("\n");
  return prompt.length > 2400 ? prompt.slice(0, 2400) : prompt;
}
