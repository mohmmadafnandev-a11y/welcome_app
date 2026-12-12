import { serviceClient } from "./db.ts";
import {
  AppError,
  insufficientCredits,
  notFound,
  validationError,
} from "./errors.ts";

type Row = Record<string, unknown>;

interface BillingSettings {
  generationCreditCost: number;
  editCreditCost: number;
  demoUpgradesEnabled: boolean;
  creditExpiryDays: number | null;
}

function int(value: unknown, fallback = 0): number {
  const parsed = Number(value);
  return Number.isFinite(parsed) ? Math.trunc(parsed) : fallback;
}

function nullableInt(value: unknown): number | null {
  if (value === null || value === undefined || value === "") return null;
  const parsed = Number(value);
  return Number.isFinite(parsed) ? Math.trunc(parsed) : null;
}

function nullableString(value: unknown): string | null {
  const text = value === null || value === undefined ? "" : String(value).trim();
  return text.length > 0 ? text : null;
}

function mapPlan(row: Row): Row {
  return {
    id: String(row.id ?? ""),
    displayName: String(row.display_name ?? ""),
    description: String(row.description ?? ""),
    creditAllowance: nullableInt(row.credit_allowance),
    welcomeCredits: int(row.welcome_credits),
    billingInterval: String(row.billing_interval ?? "monthly"),
    features: Array.isArray(row.features)
      ? row.features.map((item) => String(item))
      : [],
    entitlements:
      row.entitlements && typeof row.entitlements === "object"
        ? row.entitlements
        : {},
    isActive: row.is_active !== false,
    sortOrder: int(row.sort_order),
    // Future pricing fields. The current UI must not render invented prices.
    priceCents: nullableInt(row.price_cents),
    currency: nullableString(row.currency),
  };
}

function mapAccount(row: Row): Row {
  return {
    uid: String(row.firebase_uid ?? ""),
    planId: String(row.plan_id ?? "free"),
    balance: int(row.balance),
    planStartedAt: nullableString(row.plan_started_at),
    planRenewsAt: nullableString(row.plan_renews_at),
    welcomeGrantedAt: nullableString(row.welcome_granted_at),
    updatedAt: nullableString(row.updated_at),
  };
}

function mapTransaction(row: Row): Row {
  return {
    id: String(row.id ?? ""),
    kind: String(row.kind ?? "adjustment"),
    amount: int(row.amount),
    balanceAfter: int(row.balance_after),
    description: String(row.description ?? ""),
    referenceType: nullableString(row.reference_type),
    referenceId: nullableString(row.reference_id),
    expiresAt: nullableString(row.expires_at),
    createdAt: nullableString(row.created_at),
  };
}

function billingError(error: unknown): AppError {
  const message = error instanceof Error ? error.message : String(error);
  if (message.includes("insufficient_credits")) return insufficientCredits();
  if (message.includes("demo_upgrades_disabled")) {
    return new AppError(
      "capability_unavailable",
      "Demo upgrades are disabled on this server.",
      403,
    );
  }
  if (message.includes("unknown_plan")) {
    return validationError("That plan is not available.");
  }
  return new AppError(
    "unknown",
    "The billing operation could not be completed.",
    500,
    true,
  );
}

export async function ensureAccount(uid: string): Promise<void> {
  const { error } = await serviceClient().rpc("billing_ensure_account", {
    p_uid: uid,
  });
  if (error) throw billingError(error);
}

export async function billingSettings(): Promise<BillingSettings> {
  const { data, error } = await serviceClient()
    .from("billing_settings")
    .select(
      "generation_credit_cost, edit_credit_cost, demo_upgrades_enabled, credit_expiry_days",
    )
    .eq("id", true)
    .maybeSingle();
  if (error || !data) {
    throw new AppError(
      "not_configured",
      "Billing is not configured on the server.",
      503,
    );
  }
  const row = data as Row;
  return {
    generationCreditCost: Math.max(0, int(row.generation_credit_cost, 5)),
    editCreditCost: Math.max(0, int(row.edit_credit_cost, 5)),
    demoUpgradesEnabled: row.demo_upgrades_enabled === true,
    creditExpiryDays: nullableInt(row.credit_expiry_days),
  };
}

async function accountRow(uid: string): Promise<Row> {
  const { data, error } = await serviceClient()
    .from("credit_accounts")
    .select(
      "firebase_uid, plan_id, balance, plan_started_at, plan_renews_at, welcome_granted_at, updated_at",
    )
    .eq("firebase_uid", uid)
    .maybeSingle();
  if (error) throw billingError(error);
  if (!data) throw notFound("The credit account could not be loaded.");
  return data as Row;
}

async function planRow(planId: string): Promise<Row> {
  const { data, error } = await serviceClient()
    .from("plans")
    .select("*")
    .eq("id", planId)
    .maybeSingle();
  if (error || !data) throw notFound("The plan could not be loaded.");
  return data as Row;
}

export async function ensureAndLoadAccount(uid: string): Promise<Row> {
  await ensureAccount(uid);
  return accountRow(uid);
}

export async function summary(uid: string): Promise<Row> {
  await ensureAccount(uid);
  const account = await accountRow(uid);
  const plan = await planRow(String(account.plan_id));
  const settings = await billingSettings();
  const { data: usage, error } = await serviceClient().rpc(
    "billing_period_usage",
    { p_uid: uid },
  );
  if (error) throw billingError(error);
  const usageRow = Array.isArray(usage) ? (usage[0] as Row | undefined) : null;

  return {
    account: mapAccount(account),
    plan: mapPlan(plan),
    usage: {
      chargedCredits: int(usageRow?.charged_credits),
      refundedCredits: int(usageRow?.refunded_credits),
      generations: int(usageRow?.generations),
    },
    generationCreditCost: settings.generationCreditCost,
    editCreditCost: settings.editCreditCost,
    demoMode: settings.demoUpgradesEnabled,
    creditExpiryDays: settings.creditExpiryDays,
  };
}

export async function plansPayload(uid: string): Promise<Row> {
  await ensureAccount(uid);
  const account = await accountRow(uid);
  const settings = await billingSettings();
  const { data, error } = await serviceClient()
    .from("plans")
    .select("*")
    .eq("is_active", true)
    .order("sort_order", { ascending: true });
  if (error) throw billingError(error);
  return {
    currentPlanId: String(account.plan_id),
    balance: int(account.balance),
    plans: (data ?? []).map((row) => mapPlan(row as Row)),
    generationCreditCost: settings.generationCreditCost,
    editCreditCost: settings.editCreditCost,
    demoMode: settings.demoUpgradesEnabled,
  };
}

export async function upgradeDemo(uid: string, planId: string): Promise<void> {
  const clean = (planId ?? "").trim();
  if (!/^[a-z0-9_-]{1,32}$/.test(clean)) {
    throw validationError("That plan is not available.");
  }
  const { error } = await serviceClient().rpc("billing_upgrade_demo", {
    p_uid: uid,
    p_plan_id: clean,
  });
  if (error) throw billingError(error);
}

export async function transactionHistory(
  uid: string,
  limitRaw: unknown,
  offsetRaw: unknown,
): Promise<Row[]> {
  await ensureAccount(uid);
  const limit = Math.min(Math.max(int(limitRaw, 30), 1), 100);
  const offset = Math.max(int(offsetRaw, 0), 0);
  const { data, error } = await serviceClient()
    .from("credit_transactions")
    .select("*")
    .eq("firebase_uid", uid)
    .order("created_at", { ascending: false })
    .range(offset, offset + limit - 1);
  if (error) throw billingError(error);
  return (data ?? []).map((row) => mapTransaction(row as Row));
}

export async function creditPacks(): Promise<Row> {
  const { data, error } = await serviceClient()
    .from("credit_packs")
    .select("*")
    .order("sort_order", { ascending: true });
  if (error) throw billingError(error);
  return {
    packs: (data ?? []).map((row) => {
      const pack = row as Row;
      return {
        id: String(pack.id ?? ""),
        displayName: String(pack.display_name ?? ""),
        description: String(pack.description ?? ""),
        credits: int(pack.credits),
        priceCents: nullableInt(pack.price_cents),
        currency: nullableString(pack.currency),
        isAvailable: pack.is_available === true,
      };
    }),
    // Real purchases are not part of Part 5. The UI shows the catalogue in a
    // disabled state rather than a fake checkout.
    purchasesAvailable: false,
  };
}

// ---------------------------------------------------------------------------
// Generation billing
// ---------------------------------------------------------------------------

async function apply(
  uid: string,
  amount: number,
  kind: string,
  idempotencyKey: string,
  description: string,
  referenceType: string,
  referenceId: string,
): Promise<number> {
  if (amount === 0) return 0;
  const { data, error } = await serviceClient().rpc("billing_apply_credit", {
    p_uid: uid,
    p_amount: amount,
    p_kind: kind,
    p_idempotency_key: idempotencyKey,
    p_description: description,
    p_reference_type: referenceType,
    p_reference_id: referenceId,
  });
  if (error) throw billingError(error);
  return int(data);
}

export async function creditCosts(): Promise<{
  generation: number;
  edit: number;
}> {
  const settings = await billingSettings();
  return {
    generation: settings.generationCreditCost,
    edit: settings.editCreditCost,
  };
}

export async function chargeJob(
  uid: string,
  jobId: string,
  credits: number,
  kind: "generate" | "edit",
): Promise<void> {
  if (credits <= 0) return;
  await apply(
    uid,
    -credits,
    "generation_charge",
    `job:${jobId}:charge`,
    kind === "edit"
      ? `Thumbnail edit (${credits} credits)`
      : `Thumbnail generation (${credits} credits)`,
    "generation_job",
    jobId,
  );
}

export async function reverseCharge(
  uid: string,
  jobId: string,
  credits: number,
  reason: string,
): Promise<void> {
  if (credits <= 0) return;
  await apply(
    uid,
    credits,
    "reversal",
    `job:${jobId}:reversal`,
    reason,
    "generation_job",
    jobId,
  );
}

export async function chargeJobRetry(
  uid: string,
  jobId: string,
  attempt: number,
  credits: number,
): Promise<void> {
  if (credits <= 0) return;
  await apply(
    uid,
    -credits,
    "generation_charge",
    `retry-job:${jobId}:${attempt}`,
    `Retried generation (${credits} credits)`,
    "generation_job",
    jobId,
  );
}

export async function chargeOutputRetry(
  uid: string,
  jobId: string,
  outputId: string,
  attempt: number,
  credits: number,
): Promise<void> {
  if (credits <= 0) return;
  await apply(
    uid,
    -credits,
    "generation_charge",
    `retry:${jobId}:${outputId}:${attempt}`,
    `Retried variation (${credits} credits)`,
    "generation_output",
    outputId,
  );
}

export async function refundOutput(
  uid: string,
  jobId: string,
  outputId: string,
  attempt: number,
  credits: number,
  reason: string,
): Promise<void> {
  if (credits <= 0) return;
  await apply(
    uid,
    credits,
    "generation_refund",
    `refund:${outputId}:${attempt}`,
    reason,
    "generation_output",
    outputId,
  );
}

export async function refundFailedOutputs(
  uid: string,
  jobId: string,
  creditsPerOutput: number,
  reason: string,
): Promise<number> {
  const { data, error } = await serviceClient()
    .from("generation_outputs")
    .select("id, attempt_count")
    .eq("job_id", jobId)
    .in("status", ["failed", "cancelled"]);
  if (error) {
    throw new AppError(
      "unknown",
      "Failed variation credits could not be refunded.",
      500,
      true,
    );
  }
  const rows = (data ?? []) as Row[];
  for (const row of rows) {
    await refundOutput(
      uid,
      jobId,
      String(row.id),
      int(row.attempt_count),
      creditsPerOutput,
      reason,
    );
  }
  return rows.length;
}

export async function creditBalance(uid: string): Promise<number> {
  await ensureAccount(uid);
  const { data, error } = await serviceClient()
    .from("credit_accounts")
    .select("balance")
    .eq("firebase_uid", uid)
    .maybeSingle();
  if (error || !data) {
    throw new AppError(
      "unknown",
      "Your credit balance could not be checked.",
      500,
      true,
    );
  }
  return int((data as Row).balance);
}

export async function reverseOutputRetry(
  uid: string,
  jobId: string,
  outputId: string,
  attempt: number,
  credits: number,
  reason: string,
): Promise<void> {
  if (credits <= 0) return;
  await apply(
    uid,
    credits,
    "reversal",
    `retry-rollback:${jobId}:${outputId}:${attempt}`,
    reason,
    "generation_output",
    outputId,
  );
}

export async function reverseJobRetry(
  uid: string,
  jobId: string,
  attempt: number,
  credits: number,
  reason: string,
): Promise<void> {
  if (credits <= 0) return;
  await apply(
    uid,
    credits,
    "reversal",
    `retry-job-rollback:${jobId}:${attempt}`,
    reason,
    "generation_job",
    jobId,
  );
}

export async function refundUnstartedJob(
  uid: string,
  jobId: string,
  attempt: number,
  credits: number,
  reason: string,
): Promise<void> {
  if (credits <= 0) return;
  await apply(
    uid,
    credits,
    "generation_refund",
    `job:${jobId}:unstarted-refund:${attempt}`,
    reason,
    "generation_job",
    jobId,
  );
}
