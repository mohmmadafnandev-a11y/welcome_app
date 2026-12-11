import { capabilityUnavailable, validationError } from "./errors.ts";

export const ASPECT_RATIOS = ["16:9", "1:1", "9:16", "4:3", "3:4"] as const;
export type AspectRatio = (typeof ASPECT_RATIOS)[number];

export const STYLES = [
  "documentary",
  "cinematic",
  "cartoon",
  "realistic",
  "minimal",
  "gaming",
  "custom",
  "ai_recommended",
] as const;
export type Style = (typeof STYLES)[number];

export interface ImageCapabilities {
  model: string;
  /** Documented ratio → pixel size. Unsupported ratios are absent. */
  sizes: Partial<Record<AspectRatio, string>>;
  supportsNegativePrompt: boolean;
  supportsSeed: boolean;
  supportsMask: boolean;
  supportsBatch: boolean;
  /** False for text-to-image models: references are only used by the text model. */
  supportsReferenceImages: boolean;
  maxInputImages: number;
  preservesInputSize: boolean;
}

/**
 * Registry for models whose documented size map we verified. Unknown models
 * are intentionally treated as unsupported until an operator supplies a size
 * map. This prevents advertising a ratio the model cannot actually produce.
 */
const REGISTRY: Record<string, Partial<Record<AspectRatio, string>>> = {
  "Qwen/Qwen-Image": {
    "16:9": "1664x928",
    "1:1": "1328x1328",
    "9:16": "928x1664",
    "4:3": "1472x1140",
    "3:4": "1140x1472",
  },
  "OpenMOSS-Team/MOSS-Image": {
    "16:9": "1344x768",
    "1:1": "1024x1024",
    "9:16": "768x1344",
    "4:3": "1152x896",
    "3:4": "896x1152",
  },
  "Kwai-Kolors/Kolors": {
    "1:1": "1024x1024",
    "9:16": "720x1280",
    "3:4": "960x1280",
  },
};

function overrideSizes(): Partial<Record<AspectRatio, string>> | null {
  const raw = Deno.env.get("SILICONFLOW_IMAGE_SIZES_JSON")?.trim() ?? "";
  if (!raw) return null;
  try {
    const parsed = JSON.parse(raw) as Record<string, string>;
    const result: Partial<Record<AspectRatio, string>> = {};
    for (const ratio of ASPECT_RATIOS) {
      const value = parsed[ratio]?.trim();
      if (value && /^\d{2,5}x\d{2,5}$/.test(value)) result[ratio] = value;
    }
    return Object.keys(result).length > 0 ? result : null;
  } catch {
    return null;
  }
}

export function imageCapabilities(model: string): ImageCapabilities {
  const sizes = overrideSizes() ?? REGISTRY[model] ?? {};
  return {
    model,
    sizes,
    supportsNegativePrompt: true,
    supportsSeed: true,
    supportsMask: false,
    supportsBatch: false,
    supportsReferenceImages: false,
    maxInputImages: 0,
    preservesInputSize: false,
  };
}

export function editCapabilities(model: string): ImageCapabilities {
  return {
    model,
    sizes: {},
    supportsNegativePrompt: true,
    supportsSeed: true,
    // The documented SiliconFlow images endpoint has no mask parameter.
    supportsMask: false,
    supportsBatch: false,
    supportsReferenceImages: true,
    // image + image2 + image3 are documented for Qwen-Image-Edit-2509.
    maxInputImages: 3,
    preservesInputSize: true,
  };
}

export function parseAspectRatio(value: unknown): AspectRatio {
  const text = typeof value === "string" ? value.trim() : "";
  if (!(ASPECT_RATIOS as readonly string[]).includes(text)) {
    throw validationError("Choose a supported aspect ratio.");
  }
  return text as AspectRatio;
}

export function parseStyle(value: unknown): Style {
  const text = typeof value === "string" ? value.trim() : "";
  if (!(STYLES as readonly string[]).includes(text)) {
    throw validationError("Choose a supported thumbnail style.");
  }
  return text as Style;
}

export function validateImageCount(value: unknown): number {
  const count = Number(value);
  if (!Number.isInteger(count) || count < 1 || count > 5) {
    throw validationError("Choose between 1 and 5 thumbnails.");
  }
  return count;
}

export function requireImageSize(
  capabilities: ImageCapabilities,
  ratio: AspectRatio,
): string {
  const size = capabilities.sizes[ratio];
  if (!size) {
    throw capabilityUnavailable(
      `The configured image model does not support the ${ratio} aspect ratio.`,
    );
  }
  return size;
}

export function validateProviderSelection(
  model: string,
  ratio: AspectRatio,
): void {
  const capabilities = imageCapabilities(model);
  const supported = Object.keys(capabilities.sizes);
  if (supported.length === 0) {
    throw capabilityUnavailable(
      "The configured image model has no verified size map. Set SILICONFLOW_IMAGE_SIZES_JSON on the server.",
    );
  }
  if (!capabilities.sizes[ratio]) {
    throw capabilityUnavailable(
      `The configured image model does not support the ${ratio} aspect ratio.`,
    );
  }
}

export function styleInstruction(style: Style): string {
  switch (style) {
    case "documentary":
      return "Documentary thumbnail: observational realism, credible detail, natural texture, restrained colour, no fantasy elements.";
    case "cinematic":
      return "Cinematic thumbnail: dramatic but motivated lighting, layered depth, filmic contrast, strong focal point.";
    case "cartoon":
      return "Cartoon thumbnail: deliberate stylised shapes, clean silhouettes, expressive faces, controlled palette.";
    case "realistic":
      return "Realistic thumbnail: photographic detail, accurate materials, natural proportions, believable light.";
    case "minimal":
      return "Minimal thumbnail: very few elements, generous negative space, one dominant focal subject, flat restrained colour.";
    case "gaming":
      return "Gaming thumbnail: high-energy composition, bold readable silhouettes, vivid but controlled lighting, game-key-art finish.";
    case "custom":
      return "Follow the creator's custom visual direction exactly; keep it coherent and readable at small sizes.";
    case "ai_recommended":
      return "Choose the visual treatment that best serves this specific video; justify it through composition, not decorative effects.";
  }
}

export function maskUnavailableMessage(model: string): string {
  return `The configured edit model (${model}) does not document mask or inpainting support. Masked replacement is unavailable until a mask-capable provider is configured.`;
}
