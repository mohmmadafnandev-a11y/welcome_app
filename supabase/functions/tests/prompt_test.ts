import {
  assertEquals,
  assertStringIncludes,
  assertThrows,
} from "jsr:@std/assert@1";
import {
  buildFinalPrompt,
  validateThumbnailPlan,
} from "../_shared/prompt.ts";
import type { ThumbnailPlan } from "../_shared/prompt.ts";
import { AppError } from "../_shared/errors.ts";

function planJson(options: {
  variations?: number;
  referenceUsage?: Array<Record<string, unknown>>;
  identityIndex?: number;
  overlay?: { enabled: boolean; text: string; placement: string };
}) {
  return {
    subject: {
      description: "A creator standing in a warm home studio.",
      key_features: ["short dark hair", "navy overshirt"],
      identity_reference_index: options.identityIndex ?? 0,
    },
    composition: {
      framing: "medium shot",
      subject_position: "left third",
      visual_hierarchy: "face first, desk second",
      negative_space: "upper right",
    },
    environment: {
      foreground: "wooden desk with a microphone",
      background: "shelves and a window",
    },
    lighting: "soft window light with a warm rim",
    camera: "35mm lens at eye level",
    color: "muted teal and amber",
    mood: "calm and confident",
    text_overlay: options.overlay ?? {
      enabled: false,
      text: "",
      placement: "",
    },
    reference_usage: options.referenceUsage ?? [],
    variations: Array.from({ length: options.variations ?? 2 }, (_, index) => ({
      prompt: `Cinematic thumbnail variation ${index + 1} with a clear focal subject and readable details at small sizes.`,
      difference: `Variation ${index + 1} changes the pose.`,
    })),
    negative_prompt: "text, logos, watermarks, extra fingers",
    style: "cinematic",
  };
}

function expectValidation(fn: () => unknown, fragment: string) {
  const error = assertThrows(fn, AppError);
  assertEquals(error.code, "validation");
  assertStringIncludes(error.message, fragment);
}

Deno.test("validateThumbnailPlan accepts a complete plan", () => {
  const plan = validateThumbnailPlan(planJson({ variations: 2 }), {
    variationCount: 2,
    referenceCount: 0,
  });

  assertEquals(plan.variations.length, 2);
  assertEquals(plan.subject.key_features.length, 2);
  assertEquals(plan.text_overlay.enabled, false);
  assertEquals(plan.text_overlay.text, "");
  assertEquals(plan.reference_usage, []);
  assertEquals(plan.negative_prompt.includes("watermarks"), true);
});

Deno.test("validateThumbnailPlan requires the exact variation count", () => {
  expectValidation(
    () =>
      validateThumbnailPlan(planJson({ variations: 2 }), {
        variationCount: 3,
        referenceCount: 0,
      }),
    "2 variations instead of 3",
  );
});

Deno.test("validateThumbnailPlan rejects invented references", () => {
  expectValidation(
    () =>
      validateThumbnailPlan(
        planJson({
          variations: 1,
          identityIndex: 1,
          referenceUsage: [
            { reference_index: 1, category: "character", use: "keep the face" },
          ],
        }),
        { variationCount: 1, referenceCount: 0 },
      ),
    "invented a character reference",
  );
});

Deno.test("validateThumbnailPlan requires supplied references to be mapped", () => {
  expectValidation(
    () =>
      validateThumbnailPlan(planJson({ variations: 1 }), {
        variationCount: 1,
        referenceCount: 1,
      }),
    "did not map the supplied reference images",
  );
});

Deno.test("validateThumbnailPlan validates reference categories and bounds", () => {
  const base = planJson({ variations: 1 });
  const invalidCategory = {
    ...base,
    reference_usage: [
      { reference_index: 1, category: "vehicle", use: "match the car" },
    ],
  };
  expectValidation(
    () =>
      validateThumbnailPlan(invalidCategory, {
        variationCount: 1,
        referenceCount: 1,
      }),
    "invalid category",
  );

  const tooMany = {
    ...base,
    reference_usage: [
      { reference_index: 1, category: "character", use: "keep the face" },
      { reference_index: 2, category: "object", use: "keep the desk" },
      { reference_index: 3, category: "other", use: "keep the mood" },
    ],
  };
  expectValidation(
    () =>
      validateThumbnailPlan(tooMany, {
        variationCount: 1,
        referenceCount: 1,
      }),
    "too many references",
  );
});

Deno.test("validateThumbnailPlan rejects text overlays without text", () => {
  expectValidation(
    () =>
      validateThumbnailPlan(
        planJson({
          variations: 1,
          overlay: { enabled: true, text: "  ", placement: "top left" },
        }),
        { variationCount: 1, referenceCount: 0 },
      ),
    "enabled text without supplying the text",
  );
});

Deno.test("validateThumbnailPlan rejects short prompts and missing sections", () => {
  const shortPrompt = planJson({ variations: 1 });
  shortPrompt.variations[0].prompt = "too short";
  expectValidation(
    () =>
      validateThumbnailPlan(shortPrompt, {
        variationCount: 1,
        referenceCount: 0,
      }),
    "invalid variation 1 length",
  );

  expectValidation(
    () =>
      validateThumbnailPlan({ ...planJson({ variations: 1 }), subject: null }, {
        variationCount: 1,
        referenceCount: 0,
      }),
    "missing subject",
  );
});

Deno.test("validateThumbnailPlan normalises whitespace", () => {
  const plan = planJson({ variations: 1 });
  plan.subject.description = "A creator   in a\nstudio.";
  const validated = validateThumbnailPlan(plan, {
    variationCount: 1,
    referenceCount: 0,
  });
  assertEquals(validated.subject.description, "A creator in a studio.");
});

Deno.test("buildFinalPrompt states the no-text rule and style", () => {
  const plan: ThumbnailPlan = validateThumbnailPlan(planJson({ variations: 2 }), {
    variationCount: 2,
    referenceCount: 0,
  });
  const prompt = buildFinalPrompt(plan, 1, "cinematic", "16:9");

  assertStringIncludes(prompt, "Cinematic thumbnail variation 1");
  assertStringIncludes(prompt, "16:9");
  assertStringIncludes(prompt, "Cinematic style:");
  assertStringIncludes(prompt, "No text, captions, letters, logos or watermarks.");
  assertEquals(prompt.includes("Identity and appearance guidance"), false);
});

Deno.test("buildFinalPrompt includes the full style instruction, not just a name", () => {
  const plan: ThumbnailPlan = validateThumbnailPlan(planJson({ variations: 1 }), {
    variationCount: 1,
    referenceCount: 0,
  });
  const prompt = buildFinalPrompt(plan, 1, "gaming", "16:9");

  assertStringIncludes(prompt, "Gaming style:");
  assertStringIncludes(prompt, "high-impact game-inspired composition");
  assertEquals(prompt.includes("Selected style: gaming"), false);
});

Deno.test("buildFinalPrompt carries the creator's custom direction", () => {
  const plan: ThumbnailPlan = validateThumbnailPlan(planJson({ variations: 1 }), {
    variationCount: 1,
    referenceCount: 0,
  });
  const prompt = buildFinalPrompt(
    plan,
    1,
    "custom",
    "16:9",
    "soft pastel paper-cut",
  );

  assertStringIncludes(prompt, "soft pastel paper-cut");
  assertStringIncludes(prompt, "custom visual direction");
});

Deno.test("buildFinalPrompt includes identity guidance only for real references", () => {
  const plan: ThumbnailPlan = validateThumbnailPlan(
    planJson({
      variations: 1,
      identityIndex: 1,
      referenceUsage: [
        { reference_index: 1, category: "character", use: "same face and hair" },
      ],
    }),
    { variationCount: 1, referenceCount: 1 },
  );
  const prompt = buildFinalPrompt(plan, 1, "photorealistic", "9:16");
  assertStringIncludes(prompt, "character reference 1: same face and hair");
  assertStringIncludes(prompt, "9:16");
});

Deno.test("buildFinalPrompt includes explicit overlay text when enabled", () => {
  const plan: ThumbnailPlan = validateThumbnailPlan(
    planJson({
      variations: 1,
      overlay: { enabled: true, text: "EDIT FASTER", placement: "top left" },
    }),
    { variationCount: 1, referenceCount: 0 },
  );
  const prompt = buildFinalPrompt(plan, 1, "gaming", "1:1");
  assertStringIncludes(prompt, 'Include the exact text "EDIT FASTER" at top left');
  assertStringIncludes(prompt, "Spell it exactly");
});

Deno.test("buildFinalPrompt rejects an out-of-range variation", () => {
  const plan = validateThumbnailPlan(planJson({ variations: 1 }), {
    variationCount: 1,
    referenceCount: 0,
  });
  expectValidation(() => buildFinalPrompt(plan, 2, "minimalist", "4:3"), "out of range");
});
