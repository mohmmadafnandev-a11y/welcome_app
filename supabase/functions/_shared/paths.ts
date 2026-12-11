import { validationError } from "./errors.ts";

const ID_PATTERN = /^[A-Za-z0-9_-]{1,100}$/;

export function requireId(value: unknown, label: string): string {
  const text = typeof value === "string" ? value.trim() : "";
  if (!ID_PATTERN.test(text)) {
    throw validationError(`The ${label} identifier is invalid.`);
  }
  return text;
}

export function requireUid(value: string): string {
  if (!ID_PATTERN.test(value)) {
    throw validationError("The session identifier is invalid.");
  }
  return value;
}

export function buildGeneratedPath(args: {
  uid: string;
  projectId: string;
  imageId: string;
  extension: string;
}): string {
  return `${args.uid}/projects/${args.projectId}/generated/${args.imageId}.${args.extension}`;
}

export function buildMaskPath(args: {
  uid: string;
  projectId: string;
  editId: string;
  extension: string;
}): string {
  return `${args.uid}/projects/${args.projectId}/masks/${args.editId}.${args.extension}`;
}

export function buildReplacementPath(args: {
  uid: string;
  projectId: string;
  editId: string;
  extension: string;
}): string {
  return `${args.uid}/projects/${args.projectId}/replacements/${args.editId}.${args.extension}`;
}

/**
 * Validates a client-supplied storage path for a mask or replacement image.
 * The path must sit under the authenticated owner's project folder.
 */
export function requireOwnedProjectPath(
  value: unknown,
  args: { uid: string; projectId: string },
): string {
  const text = typeof value === "string" ? value.trim() : "";
  const prefix = `${args.uid}/projects/${args.projectId}/`;
  if (
    text.length === 0 ||
    text.length > 400 ||
    text.includes("..") ||
    text.includes("\\") ||
    !text.startsWith(prefix)
  ) {
    throw validationError("The uploaded edit asset path is invalid.");
  }
  const rest = text.slice(prefix.length);
  if (!/^(masks|replacements)\/[A-Za-z0-9_.-]{1,160}$/.test(rest)) {
    throw validationError("The uploaded edit asset path is invalid.");
  }
  return text;
}

export function extensionForMime(mime: string): string {
  switch (mime) {
    case "image/png":
      return "png";
    case "image/webp":
      return "webp";
    case "image/heic":
      return "heic";
    default:
      return "jpg";
  }
}
