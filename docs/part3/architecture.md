# StillCraft — Part 3 architecture

Part 3 implements the core application: persisted projects, reference uploads,
the Gallery split, archive, duplicate, edit and delete. It deliberately does not
include AI generation, image editing, credits, payments or social features.

## Layers

```
lib/features/projects/
  domain/       models, preferences, validation, ownership guard
  data/         repository contract, Supabase implementation, failure mapping
  application/  Riverpod providers, ProjectActions, image picker boundary
  presentation/ Home-adjacent screens, editor, details, archive, widgets

lib/features/home/          real project grid + create FAB + archive entry
lib/features/gallery/       Generated / Uploaded gallery
lib/core/widgets/           shared glass, buttons, states, media widgets
```

The domain layer has no Supabase, Firebase or Flutter widget dependencies except
`@immutable` and `ImageProvider`, so its rules are unit-testable.

## Models

| Type | Responsibility |
| --- | --- |
| `Project` | Persisted project row + display labels + `copyWith` |
| `ProjectImage` | One stored image (`generated` or `uploaded`) and its project relation |
| `ProjectInput` | User-editable form fields and canonical `toMap` |
| `ProjectDetails` | Project plus images; derives `previewPath` |
| `ProjectStyle`, `AspectRatioChoice`, `ProjectImageKind`, `ReferenceCategory` | Stable storage vocabularies |
| `ReferenceFile` | A picked local file (path or recovered bytes) |
| `ProjectValidation` | Content and quantity rules |

`ProjectInput.toMap()` is the single place that maps UI values to database
columns. Keyword normalization (trim, collapse spaces, case-insensitive dedupe,
20 keywords × 40 characters) happens in `project_input.dart` and is reused by
the form and validation.

## Persistence contract

`ProjectRepository` exposes only session-scoped operations:

```dart
fetchActiveProjects(), fetchArchivedProjects(), fetchProject(id)
fetchProjectDetails(id), fetchGalleryImages(kind)
createProject(projectId:, input:), updateProject(...)
duplicateProject(projectId:, newProjectId:, title:)
archiveProject(id), unarchiveProject(id), deleteProject(id)
uploadReference(projectId:, imageId:, file:, category:)
updateImageCategory(imageId:, category:), deleteImage(imageId)
createSignedUrl(path)
```

No method accepts an owner id. `SupabaseProjectRepository` derives the UID from
`FirebaseAuth.instance.currentUser` and additionally filters every query by it.
The database repeats the check through RLS, so a forged request is rejected even
if the client is modified.

`project_providers.dart` wraps the contract:

- `activeProjectsProvider`, `archivedProjectsProvider` — lists.
- `galleryImagesProvider(kind)` — autoDispose family; the `kind` filter is
  applied in SQL, not by post-filtering in the UI.
- `projectDetailsProvider(id)` — autoDispose family.
- `signedUrlProvider(path)` — autoDispose family.
- `ProjectActions` — mutations plus cache invalidation.
- `_UnavailableProjectRepository` — truthful `notConfigured` failure when build
  defines are missing; it never returns sample data.

All data providers set `retry: _noAutomaticRetry`. Riverpod 3's default retry
would hide a backend failure behind roughly 30 seconds of backoff; the product
requires an immediate error state with an explicit Retry button.

## Flows

### Create

1. `/projects/new` opens the full-screen editor.
2. Picking images only stages `ReferenceFile`s with categories. **Nothing is
   uploaded until the user submits.**
3. On submit, the client generates a stable project id once.
4. `createProject` performs `upsert(onConflict: 'id')`, so a retry after a
   timeout returns the same row.
5. Each reference is uploaded to `…/references/<imageId>.<ext>` with
   `upsert: true`, then its metadata row is upserted with the same image id.
6. If a metadata insert fails, the repository checks for the row and removes the
   uploaded object when it is missing.
7. Partial upload failure keeps the created project and offers
   **Retry failed uploads** or **Finish without failed images**.
8. A completed create replaces the editor with the project details route.

The submit path is guarded by `_busy`, `_completed` and a project-id check, so
double taps cannot create a second project even before the new route paints.

### Edit

- Existing fields are loaded from `ProjectDetails`.
- Removed references are only deleted after metadata is saved; failures are
  reported in place.
- Updates use `.update(...).eq('id').eq('firebase_uid', uid)` and a missing row
  maps to `notFound`.

### Duplicate

- Copies metadata into a new project id.
- Copies every storage object with `storage.copy`, then inserts new image rows
  with fresh ids.
- Repoints `cover_image_path` when the source cover is copied.
- On any failure, removes copied objects and the created project (best effort).

### Archive and delete

- Archive sets `archived_at`; the project leaves Home and appears in Archive.
- Archive is not deletion: the details screen offers Restore, and only Delete
  removes data.
- Delete removes database rows first (cascade removes images), then best-effort
  storage cleanup. Delete of a generated image repairs the project cover.
- Every destructive action uses a glass confirmation that only closes after the
  backend confirms success. Failures stay in the dialog.

### Gallery

- `kind` is a database column. Generated and uploaded images are separate
  queries, so a reference can never be labelled as a generated thumbnail.
- Uploaded cards show their reference category; generated cards show
  "Generated".
- Empty states are distinct and truthful: generated says generation is a later
  phase; uploaded offers creating a project.
- Image details allow opening the project, changing a reference category, and
  deleting the image.

## UI structure

| Route | Screen |
| --- | --- |
| `/home` | Project grid, FAB, archive/account actions, loading/error/empty |
| `/gallery` | Segmented Generated/Uploaded grid |
| `/projects/new` | Create editor |
| `/projects/:id` | Project details |
| `/projects/:id/edit` | Edit editor |
| `/archive` | Archived project grid with restore/delete menu |
| `/settings` | Adds an Archived projects entry |

The create/edit route uses a short fade + rise transition; the shell keeps its
three tabs and branch state.

## Responsive and accessibility

- Project and gallery grids use explicit `mainAxisExtent` per column count;
  caption height grows with the active text scaler so 1.3× text never clips.
- The details placeholder keeps a 16:9 minimum but grows with content on narrow
  screens or large text.
- The empty project title placeholder is wrapped/scaled rather than clipped.
- The floating nav bar now shrink-wraps its height. Previously its expanding
  `Center` filled the scaffold, blocking taps and pushing floating SnackBars off
  screen.
- Glass sheets use the root navigator so they paint above the shell nav bar
  instead of underneath it.
- Images are decoded at bounded cache widths (240–1400 px) and use signed-URL
  providers that are autoDispose.

## Security summary

- Owner is always the Firebase session subject; RLS checks the same claim.
- Private bucket, short-lived signed URLs, no public object URLs.
- Path owner prefix is validated by storage policies.
- Project/image ids are checked against a strict pattern before storage paths
  are built.
- Service-role key is never shipped.
- Failure messages are mapped from raw PostgREST/Storage errors to safe text.

## Known architectural limits

- `project_images.width/height` rely on `ui.ImageDescriptor`; unsupported
  formats yield null dimensions instead of failing the upload.
- Duplicate/delete rollback is best effort for storage; orphaned objects remain
  private to their owner.
- Generation is represented by the `generated` kind and `cover_image_path`, but
  no writer for them exists yet.
