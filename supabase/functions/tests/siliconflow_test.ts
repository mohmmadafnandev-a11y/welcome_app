import {
  assertEquals,
  assertRejects,
  assertThrows,
  assertStringIncludes,
} from "jsr:@std/assert@1";
import {
  base64Encode,
  buildSiliconFlowPayload,
  downloadImage,
  extensionForMime,
  parseSiliconFlowResponse,
  readImageDimensions,
  requestImage,
  sniffImageMime,
  toDataUrl,
} from "../_shared/siliconflow.ts";
import { AppError } from "../_shared/errors.ts";

const png = new Uint8Array([
  0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a,
  0x00, 0x00, 0x00, 0x0d,
  0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x04, 0x00,
  0x00, 0x00, 0x02, 0x00,
  0x08, 0x06, 0x00, 0x00, 0x00,
]);

const jpeg = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10, 0x4a, 0x46]);

const webp = new Uint8Array([
  0x52, 0x49, 0x46, 0x46, 0x10, 0x00, 0x00, 0x00,
  0x57, 0x45, 0x42, 0x50, 0x56, 0x50, 0x38, 0x58,
]);

function expectProviderError(fn: () => unknown, code: string) {
  const error = assertThrows(fn, AppError);
  assertEquals(error.code, code);
  return error;
}

Deno.test("payload keeps only documented fields", () => {
  const payload = buildSiliconFlowPayload({
    model: "Qwen/Qwen-Image",
    prompt: "A thumbnail",
    negativePrompt: "  text, logos  ",
    imageSize: "1664x928",
    seed: -12345,
  });

  assertEquals(payload.model, "Qwen/Qwen-Image");
  assertEquals(payload.prompt, "A thumbnail");
  assertEquals(payload.negative_prompt, "text, logos");
  assertEquals(payload.image_size, "1664x928");
  assertEquals(payload.seed, 12345);
  assertEquals("X-Enable-Watermark" in payload, false);
});

Deno.test("negative prompts are bounded and omitted when blank", () => {
  const payload = buildSiliconFlowPayload({
    model: "m",
    prompt: "p",
    negativePrompt: "x".repeat(900),
  });
  assertEquals((payload.negative_prompt as string).length, 500);

  const blank = buildSiliconFlowPayload({
    model: "m",
    prompt: "p",
    negativePrompt: "   ",
  });
  assertEquals("negative_prompt" in blank, false);
});

Deno.test("edits omit image_size and pass up to two references", () => {
  const payload = buildSiliconFlowPayload({
    model: "Qwen/Qwen-Image-Edit-2509",
    prompt: "Replace the background",
    seed: 7,
    image: "data:image/png;base64,AAA",
    image2: "data:image/png;base64,BBB",
  });
  assertEquals("image_size" in payload, false);
  assertEquals(payload.image, "data:image/png;base64,AAA");
  assertEquals(payload.image2, "data:image/png;base64,BBB");
  assertEquals(payload.seed, 7);
});

Deno.test("parseSiliconFlowResponse accepts url and base64 results", () => {
  assertEquals(
    parseSiliconFlowResponse({ images: [{ url: "https://cdn.test/a.png" }] }),
    { url: "https://cdn.test/a.png", b64: undefined },
  );
  assertEquals(
    parseSiliconFlowResponse({ images: [{ b64_json: "AAA" }] }),
    { url: undefined, b64: "AAA" },
  );
});

Deno.test("parseSiliconFlowResponse rejects missing or non-http images", () => {
  expectProviderError(() => parseSiliconFlowResponse({}), "provider_invalid");
  expectProviderError(
    () => parseSiliconFlowResponse({ images: [] }),
    "provider_invalid",
  );
  expectProviderError(
    () => parseSiliconFlowResponse({ images: [{ url: "file:///etc/passwd" }] }),
    "provider_invalid",
  );
  expectProviderError(
    () => parseSiliconFlowResponse({ images: [{ b64_json: 42 }] }),
    "provider_invalid",
  );
});

Deno.test("sniffImageMime recognises real headers only", () => {
  assertEquals(sniffImageMime(png), "image/png");
  assertEquals(sniffImageMime(jpeg), "image/jpeg");
  assertEquals(sniffImageMime(webp), "image/webp");
  assertEquals(sniffImageMime(new Uint8Array([1, 2, 3, 4, 5])), null);
  assertEquals(sniffImageMime(new Uint8Array()), null);
});

Deno.test("extensionForMime maps supported formats", () => {
  assertEquals(extensionForMime("image/png"), "png");
  assertEquals(extensionForMime("image/webp"), "webp");
  assertEquals(extensionForMime("image/jpeg"), "jpg");
  assertEquals(extensionForMime("image/unknown"), "jpg");
});

Deno.test("readImageDimensions reads PNG, JPEG and WebP", () => {
  assertEquals(readImageDimensions(png), { width: 1024, height: 512 });

  const jpegWithSof = new Uint8Array([
    0xff, 0xd8,
    0xff, 0xc0, 0x00, 0x11, 0x08,
    0x02, 0x58, 0x03, 0x20,
    0x03, 0x01, 0x22, 0x00, 0x02, 0x11, 0x01, 0x03, 0x11, 0x01,
  ]);
  assertEquals(readImageDimensions(jpegWithSof), { width: 800, height: 600 });

  const vp8x = new Uint8Array(30);
  vp8x.set([0x52, 0x49, 0x46, 0x46], 0);
  vp8x.set([0x57, 0x45, 0x42, 0x50, 0x56, 0x50, 0x38, 0x58], 8);
  vp8x[24] = 0x3f;
  vp8x[27] = 0x1f;
  assertEquals(readImageDimensions(vp8x), { width: 64, height: 32 });

  assertEquals(readImageDimensions(new Uint8Array([1, 2, 3])), null);
});

Deno.test("base64 helpers round-trip binary data", () => {
  const bytes = new Uint8Array([0, 1, 2, 250, 255]);
  const encoded = base64Encode(bytes);
  assertEquals(encoded, "AAEC+v8=");
  assertEquals(
    toDataUrl(bytes, "image/png"),
    "data:image/png;base64,AAEC+v8=",
  );
});

Deno.test("downloadImage decodes base64 bytes and sniffs the type", async () => {
  const image = await downloadImage(
    { b64: base64Encode(png) },
    { timeoutMs: 1000 },
  );
  assertEquals(image.mimeType, "image/png");
  assertEquals(image.extension, "png");
  assertEquals(image.bytes.length, png.length);
});

Deno.test("downloadImage rejects invalid base64, empty and unknown data", async () => {
  await assertRejects(
    () => downloadImage({ b64: "!!!not-base64!!!" }, { timeoutMs: 1000 }),
    AppError,
    "corrupt image data",
  );
  await assertRejects(
    () =>
      downloadImage(
        { b64: base64Encode(new Uint8Array()) },
        { timeoutMs: 1000 },
      ),
    AppError,
    "was empty",
  );
  await assertRejects(
    () =>
      downloadImage(
        { b64: base64Encode(new Uint8Array([9, 9, 9, 9])) },
        { timeoutMs: 1000 },
      ),
    AppError,
    "not a supported image",
  );
});

Deno.test("provider HTTP errors are mapped to safe retryable failures", async () => {
  const originalFetch = globalThis.fetch;
  globalThis.fetch = () =>
    Promise.resolve(new Response("busy", { status: 429 }));
  try {
    const error = await assertRejects(
      () =>
        requestImage(
          { model: "m", prompt: "p" },
          { apiKey: "key", timeoutMs: 1000 },
        ),
      AppError,
    );
    assertEquals(error.code, "rate_limited");
    assertStringIncludes(error.userMessage, "busy");
  } finally {
    globalThis.fetch = originalFetch;
  }
});
