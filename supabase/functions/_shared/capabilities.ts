import { capabilityUnavailable, validationError } from "./errors.ts";

export const ASPECT_RATIOS = ["16:9", "1:1", "9:16", "4:3", "3:4"] as const;
export type AspectRatio = (typeof ASPECT_RATIOS)[number];

export const STYLE_IDS = [
  "documentary",
  "cinematic",
  "photorealistic",
  "render_3d",
  "cartoon_3d",
  "cartoon_2d",
  "anime",
  "comic_book",
  "minimalist",
  "editorial",
  "luxury",
  "vintage",
  "retro_pop",
  "neon_noir",
  "fantasy",
  "sci_fi",
  "dark_moody",
  "bright_playful",
  "sports_action",
  "gaming",
  "food_photography",
  "travel_adventure",
  "infographic",
  "surreal",
] as const;
export type Style = (typeof STYLE_IDS)[number];

export type StyleMode = Style | "custom" | "ai_recommended";

/** Every value the project `style` column may contain. */
export const STYLES = [...STYLE_IDS, "custom", "ai_recommended"] as const;

export const STYLE_NAMES: Record<Style, string> = {
  documentary: "Documentary",
  cinematic: "Cinematic",
  photorealistic: "Photorealistic",
  render_3d: "3D Render",
  cartoon_3d: "3D Cartoon",
  cartoon_2d: "2D Cartoon",
  anime: "Anime",
  comic_book: "Comic Book",
  minimalist: "Minimalist",
  editorial: "Editorial",
  luxury: "Luxury",
  vintage: "Vintage",
  retro_pop: "Retro Pop",
  neon_noir: "Neon Noir",
  fantasy: "Fantasy",
  sci_fi: "Sci-Fi",
  dark_moody: "Dark & Moody",
  bright_playful: "Bright & Playful",
  sports_action: "Sports Action",
  gaming: "Gaming",
  food_photography: "Food Photography",
  travel_adventure: "Travel & Adventure",
  infographic: "Infographic",
  surreal: "Surreal",
};

/** Style definitions from the StillCraft 24-style reference document. */
export const STYLE_DESCRIPTIONS: Record<Style, string> = {
  documentary:
    "Authentic, cinematic documentary photography; natural lighting, realistic environments, restrained color grading, and an editorial sense of truth.",
  cinematic:
    "Film-poster composition with dramatic but believable lighting, strong subject separation, atmospheric depth, and a polished movie still aesthetic.",
  photorealistic:
    "Highly realistic photography, natural textures, accurate proportions, convincing materials, and lifelike lighting.",
  render_3d:
    "High-quality 3D-rendered subjects and environments with refined materials, realistic shadows, dimensional depth, and clean composition.",
  cartoon_3d:
    "Expressive stylized 3D characters, appealing shapes, soft detailed materials, vibrant but controlled colors, and family-friendly polish.",
  cartoon_2d:
    "Clean 2D illustrated characters, readable silhouettes, expressive poses, confident outlines, and a cohesive illustrated palette.",
  anime:
    "Anime-inspired illustration with expressive faces, deliberate linework, stylized lighting, dynamic framing, and carefully controlled detail.",
  comic_book:
    "Bold graphic-novel artwork, strong ink contours, energetic poses, dramatic shadows, and selective halftone or print texture.",
  minimalist:
    "Very few visual elements, generous negative space, simple geometry, restrained colors, and one unmistakable focal subject.",
  editorial:
    "Sophisticated magazine-style art direction, balanced typography space, intentional cropping, refined color palette, and clear visual hierarchy.",
  luxury:
    "Premium restrained art direction, elegant lighting, rich material detail, precise composition, and a sophisticated limited palette.",
  vintage:
    "Period-inspired visual treatment with aged color character, subtle grain, era-appropriate styling, and an intentionally nostalgic mood.",
  retro_pop:
    "Bold retro-inspired colors, graphic shapes, playful contrast, and energetic composition with a clean contemporary finish.",
  neon_noir:
    "Night-time atmosphere, selective neon illumination, deep shadows, reflective surfaces, and a controlled high-contrast palette.",
  fantasy:
    "Imaginative worlds, magical atmosphere, rich environmental detail, dramatic scale, and coherent fantasy art direction.",
  sci_fi:
    "Futuristic environments and technology, clean speculative design, atmospheric lighting, and believable world-building details.",
  dark_moody:
    "Low-key lighting, deep tonal range, atmospheric shadows, restrained highlights, and a serious dramatic mood.",
  bright_playful:
    "Optimistic high-key lighting, cheerful controlled colors, friendly visual energy, and an immediately readable subject.",
  sports_action:
    "Dynamic athletic moment, strong motion impression, crisp subject emphasis, energetic framing, and stadium or venue atmosphere.",
  gaming:
    "High-impact gaming-inspired composition, dramatic character or environment focus, rich game-world detail, and clear visual hierarchy.",
  food_photography:
    "Appetizing realistic food styling, carefully shaped light, tactile textures, fresh color, and close-up composition.",
  travel_adventure:
    "Expansive sense of place, compelling landscapes, environmental scale, natural light, and an adventurous editorial mood.",
  infographic:
    "Structured visual explanation using simple diagrams, clear grouping, restrained iconography, and space for readable labels.",
  surreal:
    "Unexpected but visually coherent combinations, imaginative scale or perspective, dreamlike atmosphere, and deliberate art direction.",
};

/** Aliases stored by earlier app versions; still accepted when reading old projects. */
const LEGACY_STYLE_ALIASES: Record<string, Style> = {
  minimal: "minimalist",
  realistic: "photorealistic",
  cartoon: "cartoon_2d",
};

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

export function parseStyle(value: unknown): StyleMode {
  const text = typeof value === "string" ? value.trim() : "";
  const base = text.toLowerCase().startsWith("custom:")
    ? "custom"
    : LEGACY_STYLE_ALIASES[text.toLowerCase()] ?? text.toLowerCase();
  if (!(STYLES as readonly string[]).includes(base)) {
    throw validationError("Choose a supported thumbnail style.");
  }
  return base as StyleMode;
}

/** Free text stored after `custom:` in the project style column. */
export function parseStyleDetail(value: unknown): string {
  const text = typeof value === "string" ? value.trim() : "";
  if (!text.toLowerCase().startsWith("custom:")) return "";
  const detail = text.slice("custom:".length).trim();
  if (detail.length < 3 || detail.length > 120) {
    throw validationError(
      "Describe your custom style in 3 to 120 characters.",
    );
  }
  return detail;
}

/** One line per predefined style, for the planning model. */
export function styleCatalogText(): string {
  return STYLE_IDS.map(
    (id) => `${id} — ${STYLE_NAMES[id]}: ${STYLE_DESCRIPTIONS[id]}`,
  ).join("\n");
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

export function styleInstruction(style: StyleMode, detail = ""): string {
  if (style === "custom") {
    const custom = detail.trim();
    return custom
      ? `Follow the creator's custom visual direction exactly: ${custom}. Keep it coherent and readable at thumbnail scale.`
      : "Follow the creator's custom visual direction exactly; keep it coherent and readable at small sizes.";
  }
  if (style === "ai_recommended") {
    return "Use the single most suitable style from the 24-style library for this specific video; express it through composition, lighting and rendering, not decorative effects.";
  }
  switch (style) {
    case "documentary":
      return "Documentary style: authentic observational photography, natural available light, credible real-world environment, restrained colour grading, editorial truth. Avoid stylisation and staged fantasy.";
    case "cinematic":
      return "Cinematic style: film-poster composition, dramatic but motivated lighting, strong subject separation, atmospheric depth and a polished movie-still finish.";
    case "photorealistic":
      return "Photorealistic style: camera-real textures, accurate proportions, convincing materials and lifelike lighting; no illustration or painterly rendering.";
    case "render_3d":
      return "3D render style: high-quality rendered subject and environment, refined physical materials, realistic soft shadows, dimensional depth and a clean, deliberate layout.";
    case "cartoon_3d":
      return "3D cartoon style: expressive stylised 3D character, appealing rounded shapes, soft detailed materials, vibrant but controlled colour and family-friendly polish.";
    case "cartoon_2d":
      return "2D cartoon style: clean illustrated forms, confident outlines, readable silhouettes, expressive pose and a cohesive limited palette.";
    case "anime":
      return "Anime style: anime-inspired illustration with expressive face, deliberate linework, stylised lighting, dynamic framing and controlled detail density.";
    case "comic_book":
      return "Comic book style: bold graphic-novel artwork with strong ink contours, energetic pose, dramatic shadow shapes and selective halftone or print texture.";
    case "minimalist":
      return "Minimalist style: very few elements, generous negative space, simple geometry, restrained colour and one unmistakable focal subject.";
    case "editorial":
      return "Editorial style: sophisticated magazine art direction, intentional crop, refined palette, clear visual hierarchy and balanced space where typography would sit.";
    case "luxury":
      return "Luxury style: premium restraint, elegant shaped lighting, rich material detail, precise composition and a sophisticated limited palette.";
    case "vintage":
      return "Vintage style: period-inspired treatment with aged colour character, subtle grain, era-appropriate styling and an intentionally nostalgic mood.";
    case "retro_pop":
      return "Retro pop style: bold retro-inspired colour, graphic shapes, playful contrast and an energetic composition finished cleanly for modern screens.";
    case "neon_noir":
      return "Neon noir style: night atmosphere, selective neon illumination, deep shadows, reflective surfaces and a controlled high-contrast palette.";
    case "fantasy":
      return "Fantasy style: imaginative world, magical atmosphere, rich environmental detail, dramatic scale and coherent fantasy art direction.";
    case "sci_fi":
      return "Sci-fi style: futuristic environment and technology, clean speculative design, atmospheric lighting and believable world-building detail.";
    case "dark_moody":
      return "Dark and moody style: low-key lighting, deep tonal range, atmospheric shadows, restrained highlights and a serious dramatic mood.";
    case "bright_playful":
      return "Bright and playful style: optimistic high-key lighting, cheerful controlled colour, friendly energy and an immediately readable subject.";
    case "sports_action":
      return "Sports action style: dynamic athletic moment, strong motion impression, crisp subject emphasis, energetic framing and venue atmosphere.";
    case "gaming":
      return "Gaming style: high-impact game-inspired composition, dramatic character or environment focus, rich world detail and a clear visual hierarchy.";
    case "food_photography":
      return "Food photography style: appetising realistic food styling, carefully shaped light, tactile texture, fresh colour and a close-up composition.";
    case "travel_adventure":
      return "Travel and adventure style: expansive sense of place, compelling landscape, environmental scale, natural light and an adventurous editorial mood.";
    case "infographic":
      return "Infographic style: structured visual explanation with simple diagrammatic shapes, clear grouping and restrained iconography; leave clean space for labels but do not render readable text.";
    case "surreal":
      return "Surreal style: unexpected yet coherent combinations, imaginative scale or perspective, dreamlike atmosphere and deliberate art direction.";
  }
}

export function maskUnavailableMessage(model: string): string {
  return `The configured edit model (${model}) does not document mask or inpainting support. Masked replacement is unavailable until a mask-capable provider is configured.`;
}
