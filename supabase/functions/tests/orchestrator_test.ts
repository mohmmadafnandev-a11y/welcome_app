import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { STYLE_IDS, type ImageCapabilities } from "../_shared/capabilities.ts";
import {
  buildOrchestrationRequest,
  type OrchestrationInput,
  type OrchestrationProject,
  userText,
} from "../_shared/orchestrator.ts";

const capabilities: ImageCapabilities = {
  model: "Qwen-Image",
  sizes: {},
  supportsNegativePrompt: true,
  supportsSeed: true,
  supportsMask: false,
  supportsBatch: false,
  supportsReferenceImages: false,
  maxInputImages: 3,
  preservesInputSize: true,
};

function input(overrides: Partial<OrchestrationProject> = {}): OrchestrationInput {
  return {
    model: "Qwen-Image",
    project: {
      title: "How I edit faster",
      description: "",
      keywords: ["editing"],
      thumbnailDescription: "",
      style: "gaming",
      aspectRatio: "16:9",
      ...overrides,
    },
    requestedCount: 1,
    references: [],
    capabilities,
  };
}

Deno.test("planner prompt carries the selected style instruction", () => {
  const text = userText(input());

  assertStringIncludes(text, "Selected style: gaming");
  assertStringIncludes(text, "Gaming");
  assertStringIncludes(text, "high-impact game-inspired composition");
  assertStringIncludes(text, 'Set plan.style to "gaming"');
});

Deno.test("planner prompt carries the creator's custom direction", () => {
  const text = userText(
    input({ style: "custom", styleDetail: "soft pastel paper-cut" }),
  );

  assertStringIncludes(text, "Selected style: Custom");
  assertStringIncludes(text, "soft pastel paper-cut");
  assertEquals(text.includes("24-style library"), false);
});

Deno.test("AI recommendation sends the full 24-style library", () => {
  const text = userText(input({ style: "ai_recommended" }));

  assertStringIncludes(text, "Selected style: AI recommended");
  assertStringIncludes(text, "24-style library");
  for (const id of STYLE_IDS) {
    assertStringIncludes(text, `${id} —`);
  }
});

Deno.test("orchestration request includes the planner text and provider facts", () => {
  const request = buildOrchestrationRequest(input());
  const messages = request.messages as Array<Record<string, unknown>>;
  const content = messages[1].content as Array<Record<string, unknown>>;
  const prompt = content[0].text as string;

  assertStringIncludes(prompt, "Selected style: gaming");
  assertStringIncludes(prompt, "Provider supports negative prompt: true");
  assertStringIncludes(prompt, "No reference images were supplied");
});
