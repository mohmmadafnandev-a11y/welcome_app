import { assertEquals, assertThrows } from "jsr:@std/assert@1";
import {
  buildGeneratedPath,
  buildMaskPath,
  buildReplacementPath,
  extensionForMime,
  requireId,
  requireOwnedProjectPath,
  requireUid,
} from "../_shared/paths.ts";
import { AppError } from "../_shared/errors.ts";

function expectValidation(fn: () => unknown) {
  const error = assertThrows(fn, AppError);
  assertEquals(error.code, "validation");
  return error;
}

Deno.test("identifiers accept safe ids and reject path syntax", () => {
  assertEquals(requireId("job-1_a", "job"), "job-1_a");
  assertEquals(requireId("  firebase-uid-1  ", "session"), "firebase-uid-1");
  assertEquals(requireUid("firebase-uid-1"), "firebase-uid-1");

  expectValidation(() => requireId("", "job"));
  expectValidation(() => requireId("../etc", "job"));
  expectValidation(() => requireId("a/b", "job"));
  expectValidation(() => requireId("a".repeat(101), "job"));
  expectValidation(() => requireId(42, "job"));
  expectValidation(() => requireUid("a b"));
});

Deno.test("storage paths are built under the owner folder", () => {
  assertEquals(
    buildGeneratedPath({
      uid: "u1",
      projectId: "p1",
      imageId: "i1",
      extension: "png",
    }),
    "u1/projects/p1/generated/i1.png",
  );
  assertEquals(
    buildMaskPath({ uid: "u1", projectId: "p1", editId: "e1", extension: "png" }),
    "u1/projects/p1/masks/e1.png",
  );
  assertEquals(
    buildReplacementPath({
      uid: "u1",
      projectId: "p1",
      editId: "e1",
      extension: "jpg",
    }),
    "u1/projects/p1/replacements/e1.jpg",
  );
});

Deno.test("owned project paths accept only the owner's mask/replacement", () => {
  const args = { uid: "u1", projectId: "p1" };
  assertEquals(
    requireOwnedProjectPath("u1/projects/p1/masks/e1.png", args),
    "u1/projects/p1/masks/e1.png",
  );
  assertEquals(
    requireOwnedProjectPath(" u1/projects/p1/replacements/e1.webp ", args),
    "u1/projects/p1/replacements/e1.webp",
  );
});

Deno.test("owned project paths reject traversal and other users", () => {
  const args = { uid: "u1", projectId: "p1" };
  const invalid = [
    "",
    "u2/projects/p1/masks/e1.png",
    "u1/projects/p2/masks/e1.png",
    "u1/projects/p1/generated/e1.png",
    "u1/projects/p1/masks/../e1.png",
    "u1/projects/p1/masks/nested/e1.png",
    "u1\\projects\\p1\\masks\\e1.png",
    "u1/projects/p1/",
    "u1/projects/p1/masks/",
    `u1/projects/p1/masks/${"a".repeat(170)}.png`,
  ];
  for (const path of invalid) {
    expectValidation(() => requireOwnedProjectPath(path, args));
  }
});

Deno.test("malformed asset values are rejected, not coerced", () => {
  const args = { uid: "u1", projectId: "p1" };
  expectValidation(() => requireOwnedProjectPath(null, args));
  expectValidation(() => requireOwnedProjectPath(123, args));
});

Deno.test("extension follows the declared MIME type", () => {
  assertEquals(extensionForMime("image/png"), "png");
  assertEquals(extensionForMime("image/webp"), "webp");
  assertEquals(extensionForMime("image/heic"), "heic");
  assertEquals(extensionForMime("image/jpeg"), "jpg");
});
