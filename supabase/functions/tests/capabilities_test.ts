import { assertEquals, assertThrows, assertStringIncludes } from "jsr:@std/assert@1";
import {
  ASPECT_RATIOS,
  editCapabilities,
  imageCapabilities,
  maskUnavailableMessage,
  parseAspectRatio,
  parseStyle,
  parseStyleDetail,
  requireImageSize,
  validateImageCount,
  validateProviderSelection,
  STYLE_IDS,
  STYLES,
  styleInstruction,
} from "../_shared/capabilities.ts";
import { AppError } from "../_shared/errors.ts";

const ENV_KEY = "SILICONFLOW_IMAGE_SIZES_JSON";

function expectCode(fn: () => unknown, code: string) {
  const error = assertThrows(fn, AppError);
  assertEquals(error.code, code);
  return error;
}

Deno.test("Qwen-Image exposes only verified sizes", () => {
  Deno.env.delete(ENV_KEY);
  const capabilities = imageCapabilities("Qwen/Qwen-Image");

  assertEquals(ASPECT_RATIOS, ["16:9", "1:1", "9:16", "4:3", "3:4"]);
  assertEquals(capabilities.sizes["16:9"], "1664x928");
  assertEquals(capabilities.sizes["1:1"], "1328x1328");
  assertEquals(capabilities.sizes["9:16"], "928x1664");
  assertEquals(capabilities.sizes["4:3"], "1472x1140");
  assertEquals(capabilities.sizes["3:4"], "1140x1472");
  assertEquals(capabilities.supportsMask, false);
  assertEquals(capabilities.supportsBatch, false);
  assertEquals(capabilities.supportsReferenceImages, false);
});

Deno.test("unknown models are unsupported instead of guessed", () => {
  Deno.env.delete(ENV_KEY);
  const capabilities = imageCapabilities("unknown/model");
  assertEquals(capabilities.sizes, {});
  expectCode(
    () => validateProviderSelection("unknown/model", "16:9"),
    "capability_unavailable",
  );
});

Deno.test("a model without a ratio refuses that ratio", () => {
  Deno.env.delete(ENV_KEY);
  const kolors = imageCapabilities("Kwai-Kolors/Kolors");
  assertEquals(kolors.sizes["16:9"], undefined);
  expectCode(
    () => requireImageSize(kolors, "16:9"),
    "capability_unavailable",
  );
  assertEquals(requireImageSize(kolors, "1:1"), "1024x1024");
});

Deno.test("server size overrides replace the registry", () => {
  Deno.env.set(
    ENV_KEY,
    JSON.stringify({ "16:9": "1920x1080", "1:1": "not-a-size", "9:16": "1x1" }),
  );
  try {
    const capabilities = imageCapabilities("Qwen/Qwen-Image");
    assertEquals(capabilities.sizes["16:9"], "1920x1080");
    assertEquals(capabilities.sizes["1:1"], undefined);
    assertEquals(capabilities.sizes["9:16"], "1x1");
    assertEquals(capabilities.sizes["4:3"], undefined);
  } finally {
    Deno.env.delete(ENV_KEY);
  }
});

Deno.test("malformed overrides fall back to the verified registry", () => {
  Deno.env.set(ENV_KEY, "{not json");
  try {
    const capabilities = imageCapabilities("Qwen/Qwen-Image");
    assertEquals(capabilities.sizes["16:9"], "1664x928");
  } finally {
    Deno.env.delete(ENV_KEY);
  }
});

Deno.test("edits never claim mask or batch support", () => {
  const capabilities = editCapabilities("Qwen/Qwen-Image-Edit-2509");
  assertEquals(capabilities.supportsMask, false);
  assertEquals(capabilities.supportsBatch, false);
  assertEquals(capabilities.supportsReferenceImages, true);
  assertEquals(capabilities.maxInputImages, 3);
  assertEquals(capabilities.preservesInputSize, true);
  assertEquals(capabilities.sizes, {});
  assertStringIncludes(
    maskUnavailableMessage(capabilities.model),
    "Masked replacement is unavailable",
  );
});

Deno.test("aspect ratio and style parsing reject unknown values", () => {
  for (const ratio of ASPECT_RATIOS) {
    assertEquals(parseAspectRatio(` ${ratio} `), ratio);
  }
  expectCode(() => parseAspectRatio("21:9"), "validation");
  expectCode(() => parseAspectRatio(null), "validation");

  for (const style of STYLES) {
    assertEquals(parseStyle(style), style);
  }
  expectCode(() => parseStyle("neon"), "validation");
});

Deno.test("image count is clamped to one through five", () => {
  assertEquals(validateImageCount(1), 1);
  assertEquals(validateImageCount("5"), 5);
  expectCode(() => validateImageCount(0), "validation");
  expectCode(() => validateImageCount(6), "validation");
  expectCode(() => validateImageCount(2.5), "validation");
});

Deno.test("every style has a concrete instruction", () => {
  assertEquals(STYLE_IDS.length, 24);
  assertEquals(new Set(STYLE_IDS).size, 24);
  for (const style of STYLES) {
    const instruction = styleInstruction(style);
    assertEquals(typeof instruction, "string");
    assertEquals(instruction.length > 20, true);
  }
});

Deno.test("custom style details are validated and preserved", () => {
  assertEquals(parseStyle("custom:soft pastel paper-cut"), "custom");
  assertEquals(
    parseStyleDetail("custom:soft pastel paper-cut"),
    "soft pastel paper-cut",
  );
  assertEquals(parseStyle("minimal"), "minimalist");
  assertEquals(parseStyle("realistic"), "photorealistic");
  assertEquals(parseStyle("cartoon"), "cartoon_2d");
  assertEquals(parseStyle("ai_recommended"), "ai_recommended");
  assertEquals(parseStyleDetail("cinematic"), "");
  expectCode(() => parseStyleDetail("custom:ab"), "validation");
  const instruction = styleInstruction(
    "custom",
    "soft pastel paper-cut",
  );
  assertStringIncludes(instruction, "soft pastel paper-cut");
});
