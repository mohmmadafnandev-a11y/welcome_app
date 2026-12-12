# Database migrations

These files are the canonical, ordered migrations. They mirror the executable
SQL in the Part 2–5 docs and are written to be re-runnable.

| Order | File | Creates |
| --- | --- | --- |
| 1 | `20261201000000_profiles.sql` | `public.profiles`, RLS, column grants |
| 2 | `20261202000000_projects_storage.sql` | `projects`, `project_images`, private `project-media` bucket + policies |
| 3 | `20261203000000_generation.sql` | `generation_jobs`, `generation_outputs`, `image_edits`, Realtime publication |
| 4 | `20261204000000_billing.sql` | plans, credit accounts/ledger, subscriptions, billing RPCs, provisioning trigger |

## Apply

With the Supabase CLI:

```bash
supabase link --project-ref <your-project-ref>
supabase db push
```

Or paste the files in order into the Supabase SQL editor. Do not skip a file.

## Why copies exist

The docs keep the design rationale next to the SQL. The migration files keep
deployment deterministic. When changing one, update the other in the same pull
request so they cannot drift. `scripts/deploy-backend.ps1` runs `db push` and
then deploys both functions.
