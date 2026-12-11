# Part 4 — Image editing

## Editor

`/images/:imageId/edit` only accepts generated images owned by the signed-in
user (via the Part 3 repository). Archived projects are blocked.

- The source image is decoded at its real aspect ratio. The canvas always uses
  that ratio, so pointer positions map directly to normalized image space
  (`normalizePoint` / `denormalizePoint`) and do not depend on zoom.
- Draw mode paints freehand strokes; Move mode pans/zooms with
  `InteractiveViewer`. Undo, redo and clear operate on stroke history.
- Brush width is stored as a fraction of image width, so the mask scales with
  resolution.
- Instruction must be 5–500 characters.
- An optional replacement reference can be a PNG, JPEG or WebP; it is validated
  by extension/MIME and real magic bytes before upload.

## Mask behaviour (honest)

`renderMaskPng` paints the strokes white-on-black at the source resolution
(clamped to 4096 px). The PNG is uploaded to
`…/projects/<projectId>/masks/` and linked from the edit/output record.

The configured SiliconFlow endpoint documents no mask/inpainting parameter.
`editCapabilities().supportsMask` is therefore `false`, and region mode is
rejected server-side with `capability_unavailable` if requested as a masked
edit. The UI clearly states that the selection is saved as intent while the
instruction is applied to the whole image. No masked inpainting is claimed.

## Edit job

An edit creates:

- one `generation_jobs` row of type `edit`,
- one `generation_outputs` row with the parent image, instruction, mask path and
  replacement path,
- one `image_edits` row for history.

The provider receives the parent image (and optional replacement) as data URLs.
Edits preserve the input size; no `image_size` is sent.

## Result and history

`/edits/:jobId` shows:

- real progress while active,
- before/after comparison with a draggable divider over the actual parent and
  result images,
- the validated instruction, provider and model,
- **Keep changes** — persists the result as the project cover and marks the
  edit kept,
- **Edit again**, **Open original**, **Redo result**, **History**.

Originals are never overwritten. Every completed edit is a new image with
`parent_image_id`, and editing history lists completed and failed edits with
links to the original/result. Failed edits can be retried.

## Export

`/images/:imageId` supports:

- **Save** to the `StillCraft` gallery album (`gal`),
- **Share** through the native sheet (`share_plus`),
- zoom/pan, info, edit, history and delete.

Bytes are fetched from a short-lived signed URL, never from a public URL.
Permission denial, out-of-space, unsupported format and network failures are
mapped to human-safe messages; the UI does not crash or claim success.
