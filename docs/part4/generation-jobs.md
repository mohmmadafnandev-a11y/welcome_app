# Part 4 — Durable generation jobs

## Tables

Defined in `docs/part4/supabase_generation.sql`:

- `generation_jobs` — one row per request (`generate` or `edit`), status,
  requested/completed/failed counts, provider/model, safe error, timestamps,
  `cancel_requested`.
- `generation_outputs` — one row per variation (`<jobId>-v<n>`), its own status,
  result image id, parent image id, instruction, mask/replacement paths, model,
  safe error.
- `image_edits` — persisted editing history with parent/result image ids, kept
  timestamp and mode.

`project_images.parent_image_id` records lineage. A trigger keeps identity
columns (id, owner, project, kind, storage path) immutable.

## Lifecycle

```
queued → preparing → generating → saving → completed
                                        ↘ partially_completed
                                        ↘ failed
        ↘ cancelled (finished variations kept)
```

Outputs independently move `queued → generating → saving → completed | failed |
cancelled`. A failed variation never rolls back a completed one.

## Client contract

`GenerationRepository` is the only client surface:

| Method | Purpose |
| --- | --- |
| `startGeneration` | create/resume a job idempotently |
| `startEdit` | create an edit job for one parent image |
| `fetchJob`, `watchJob` | snapshot / stream + polling fallback |
| `fetchRecentJobs`, `fetchProjectJobs` | Home and project cards |
| `resumeJob`, `retryJob`, `cancelJob` | recovery and controls |
| `fetchEditHistory`, `fetchOutputForImage` | history/info |
| `keepEdit`, `uploadEditAsset` | keep result / mask & replacement upload |

Job and `client_request_id` values are generated client-side. The DB unique
constraint `(firebase_uid, client_request_id)` makes duplicate submissions
return the existing job instead of starting a second one. The editor additionally
disables the submit button while a request is in flight.

## Recovery

- `watchJob` subscribes to Supabase Realtime for the job and its outputs,
  deduplicates snapshots by fingerprint and falls back to 3-second polling.
- Terminal detection closes the stream.
- Home calls `recoverActiveJobs()` on open. Active jobs untouched for 45 seconds
  are resumed once via the worker. If the app/function restarts, the job is
  picked up from persisted state rather than restarted from scratch.
- Retrying a failed job/output re-queues only failed variations. Stale outputs
  are detected with `STALE_OUTPUT_MINUTES` and re-queued safely.

## Cancellation and cover policy

Cancelling sets `cancel_requested`; in-flight provider calls are allowed to
finish, completed variations are kept, and the job ends `cancelled`. A failed
or cancelled variation is never presented as a result.

The project cover is only auto-set when `cover_image_path` is still null.
“Keep changes” explicitly repoints the cover to the chosen edited result.

## Progress display

`GenerationStatusCard` shows the real stage label and `completed of requested`
counts. When nothing is complete, the bar is indeterminate; no percentage is
invented. Partial/failed jobs show the safe server error and a `Retry failed`
action.
