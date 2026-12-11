import { AppError, providerError, toSafeFailure } from "./errors.ts";

const ENDPOINT = "https://api.siliconflow.cn/v1/images/generations";
const MAX_BYTES = 25 * 1024 * 1024;

export interface SiliconFlowRequest {
  model: string;
  prompt: string;
  negativePrompt?: string;
  imageSize?: string;
  seed?: number;
  image?: string;
  image2?: string;
}

export function buildSiliconFlowPayload(
  request: SiliconFlowRequest,
): Record<string, unknown> {
  const payload: Record<string, unknown> = {
    model: request.model,
    prompt: request.prompt,
  };
  if (request.negativePrompt?.trim()) {
    payload.negative_prompt = request.negativePrompt.trim().slice(0, 500);
  }
  // Qwen-Image-Edit models do not document a custom image_size. The edit
  // result keeps the source dimensions, so omit it for edits.
  if (request.imageSize) payload.image_size = request.imageSize;
  if (request.seed !== undefined && Number.isInteger(request.seed)) {
    payload.seed = Math.abs(request.seed) % 10_000_000_000;
  }
  if (request.image) payload.image = request.image;
  if (request.image2) payload.image2 = request.image2;
  // X-Enable-Watermark is deliberately not sent: the provider default applies
  // its explicit AI-generated mark. The app does not disable it silently.
  return payload;
}

export interface ProviderImage {
  url?: string;
  b64?: string;
}

export function parseSiliconFlowResponse(
  payload: unknown,
): ProviderImage {
  const root = payload as Record<string, unknown>;
  const images = root?.images;
  if (!Array.isArray(images) || images.length === 0) {
    throw new AppError(
      "provider_invalid",
      "The image provider returned no image. Retry this variation.",
      502,
      true,
    );
  }
  const first = images[0] as Record<string, unknown>;
  const url = typeof first?.url === "string" ? first.url : undefined;
  const b64 =
    typeof first?.b64_json === "string"
      ? first.b64_json
      : typeof first?.b64 === "string"
        ? first.b64
        : undefined;
  if (!url && !b64) {
    throw new AppError(
      "provider_invalid",
      "The image provider returned an unusable result. Retry this variation.",
      502,
      true,
    );
  }
  if (url && !/^https?:\/\//i.test(url)) {
    throw new AppError(
      "provider_invalid",
      "The image provider returned an invalid image URL.",
      502,
      true,
    );
  }
  return { url, b64 };
}

export async function requestImage(
  request: SiliconFlowRequest,
  options: { apiKey: string; timeoutMs: number },
): Promise<ProviderImage> {
  let response: Response;
  try {
    response = await fetch(ENDPOINT, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${options.apiKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify(buildSiliconFlowPayload(request)),
      signal: AbortSignal.timeout(options.timeoutMs),
    });
  } catch (error) {
    const safe = toSafeFailure(error);
    throw new AppError(
      "provider_timeout",
      "The image provider did not respond in time. Retry this variation.",
      504,
      true,
    );
  }

  if (!response.ok) {
    let body = "";
    try {
      body = (await response.text()).slice(0, 500);
    } catch {
      body = "";
    }
    const safe = providerError(response.status, body);
    throw safe;
  }

  let payload: unknown;
  try {
    payload = await response.json();
  } catch {
    throw new AppError(
      "provider_invalid",
      "The image provider returned an unreadable response. Retry this variation.",
      502,
      true,
    );
  }
  return parseSiliconFlowResponse(payload);
}

export interface DownloadedImage {
  bytes: Uint8Array;
  mimeType: string;
  extension: string;
}

export async function downloadImage(
  image: ProviderImage,
  options: { timeoutMs: number },
): Promise<DownloadedImage> {
  let bytes: Uint8Array;
  if (image.b64) {
    try {
      bytes = Uint8Array.from(atob(image.b64), (char) => char.charCodeAt(0));
    } catch {
      throw new AppError(
        "provider_invalid",
        "The image provider returned corrupt image data. Retry this variation.",
        502,
        true,
      );
    }
  } else {
    let response: Response;
    try {
      response = await fetch(image.url!, {
        signal: AbortSignal.timeout(options.timeoutMs),
      });
    } catch {
      throw new AppError(
        "provider_timeout",
        "The generated image could not be downloaded. Retry this variation.",
        504,
        true,
      );
    }
    if (!response.ok) throw providerError(response.status, "");
    const length = Number(response.headers.get("content-length") ?? "0");
    if (length > MAX_BYTES) {
      throw new AppError(
        "storage_failed",
        "The generated image is larger than the storage limit.",
        502,
      );
    }
    bytes = new Uint8Array(await response.arrayBuffer());
  }

  if (bytes.length === 0) {
    throw new AppError(
      "provider_invalid",
      "The generated image was empty. Retry this variation.",
      502,
      true,
    );
  }
  if (bytes.length > MAX_BYTES) {
    throw new AppError(
      "storage_failed",
      "The generated image is larger than the storage limit.",
      502,
    );
  }

  const mimeType = sniffImageMime(bytes);
  if (!mimeType) {
    throw new AppError(
      "provider_invalid",
      "The provider returned a file that is not a supported image.",
      502,
      true,
    );
  }
  return {
    bytes,
    mimeType,
    extension: extensionForMime(mimeType),
  };
}

export function sniffImageMime(bytes: Uint8Array): string | null {
  if (bytes.length >= 3 && bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff) {
    return "image/jpeg";
  }
  if (
    bytes.length >= 8 &&
    bytes[0] === 0x89 &&
    bytes[1] === 0x50 &&
    bytes[2] === 0x4e &&
    bytes[3] === 0x47
  ) {
    return "image/png";
  }
  if (
    bytes.length >= 12 &&
    bytes[0] === 0x52 &&
    bytes[1] === 0x49 &&
    bytes[2] === 0x46 &&
    bytes[3] === 0x46 &&
    bytes[8] === 0x57 &&
    bytes[9] === 0x45 &&
    bytes[10] === 0x42 &&
    bytes[11] === 0x50
  ) {
    return "image/webp";
  }
  return null;
}

export function extensionForMime(mime: string): string {
  switch (mime) {
    case "image/png":
      return "png";
    case "image/webp":
      return "webp";
    default:
      return "jpg";
  }
}

export function toDataUrl(bytes: Uint8Array, mimeType: string): string {
  return `data:${mimeType};base64,${base64Encode(bytes)}`;
}

export function base64Encode(bytes: Uint8Array): string {
  let binary = "";
  const chunk = 0x8000;
  for (let i = 0; i < bytes.length; i += chunk) {
    binary += String.fromCharCode(...bytes.subarray(i, i + chunk));
  }
  return btoa(binary);
}

/** Bounded dimension parsing for PNG, JPEG and WebP. */
export function readImageDimensions(
  bytes: Uint8Array,
): { width: number; height: number } | null {
  if (bytes.length >= 24 && bytes[0] === 0x89 && bytes[1] === 0x50) {
    const width = readUint32(bytes, 16);
    const height = readUint32(bytes, 20);
    return width > 0 && height > 0 ? { width, height } : null;
  }
  if (bytes.length >= 4 && bytes[0] === 0xff && bytes[1] === 0xd8) {
    return readJpegDimensions(bytes);
  }
  if (
    bytes.length >= 30 &&
    bytes[8] === 0x57 &&
    bytes[9] === 0x45 &&
    bytes[10] === 0x42 &&
    bytes[11] === 0x50
  ) {
    return readWebpDimensions(bytes);
  }
  return null;
}

function readUint32(bytes: Uint8Array, offset: number): number {
  return (
    (bytes[offset] << 24) |
    (bytes[offset + 1] << 16) |
    (bytes[offset + 2] << 8) |
    bytes[offset + 3]
  ) >>> 0;
}

function readJpegDimensions(
  bytes: Uint8Array,
): { width: number; height: number } | null {
  let offset = 2;
  while (offset + 9 < bytes.length) {
    if (bytes[offset] !== 0xff) {
      offset++;
      continue;
    }
    const marker = bytes[offset + 1];
    if (marker === 0xd8 || marker === 0x01 || (marker >= 0xd0 && marker <= 0xd7)) {
      offset += 2;
      continue;
    }
    const length = (bytes[offset + 2] << 8) | bytes[offset + 3];
    if (length < 2) return null;
    const isSof =
      marker >= 0xc0 &&
      marker <= 0xcf &&
      marker !== 0xc4 &&
      marker !== 0xc8 &&
      marker !== 0xcc;
    if (isSof && offset + 9 < bytes.length) {
      const height = (bytes[offset + 5] << 8) | bytes[offset + 6];
      const width = (bytes[offset + 7] << 8) | bytes[offset + 8];
      return width > 0 && height > 0 ? { width, height } : null;
    }
    offset += 2 + length;
  }
  return null;
}

function readWebpDimensions(
  bytes: Uint8Array,
): { width: number; height: number } | null {
  const chunk = String.fromCharCode(
    bytes[12],
    bytes[13],
    bytes[14],
    bytes[15],
  );
  if (chunk === "VP8X" && bytes.length >= 30) {
    const width = 1 + (bytes[24] | (bytes[25] << 8) | (bytes[26] << 16));
    const height = 1 + (bytes[27] | (bytes[28] << 8) | (bytes[29] << 16));
    return { width, height };
  }
  if (chunk === "VP8 " && bytes.length >= 30) {
    const width = (bytes[26] | (bytes[27] << 8)) & 0x3fff;
    const height = (bytes[28] | (bytes[29] << 8)) & 0x3fff;
    return width > 0 && height > 0 ? { width, height } : null;
  }
  if (chunk === "VP8L" && bytes.length >= 25) {
    const b0 = bytes[21];
    const b1 = bytes[22];
    const b2 = bytes[23];
    const b3 = bytes[24];
    const width = 1 + (((b1 & 0x3f) << 8) | b0);
    const height = 1 + (((b3 & 0x0f) << 10) | (b2 << 2) | ((b1 & 0xc0) >> 6));
    return { width, height };
  }
  return null;
}
