# Future payment integration

Part 5 stops before any payment gateway. This document describes the contract a
real integration must satisfy so the existing ledger and UI stay trustworthy.

## Principles

1. **Server-verified payment only.** Credits are granted after the server
   verifies a provider event or a provider API lookup. A client “success”
   callback is never enough.
2. **Idempotent by provider reference.** One provider transaction grants credits
   at most once, even if the webhook is delivered repeatedly.
3. **No fake transactions.** Do not insert a `purchase` row with status
   `verified` unless a provider confirms it.
4. **Price from the server catalogue.** Read `price_cents`, `currency` and
   `provider_product_ids` from `plans`/`credit_packs`; never accept a price from
   the app.
5. **Fail closed.** Unknown products, mismatched amounts and unverified
   signatures grant nothing and are logged.

## Provider abstraction

Add a server-only module such as `supabase/functions/_shared/payments.ts` with
an interface like:

```ts
export interface PaymentProvider {
  readonly id: string;
  createCheckout(input: {
    uid: string;
    product: PaymentProduct;
    idempotencyKey: string;
  }): Promise<{ url: string; providerReference: string }>;
  verifyWebhook(request: Request): Promise<VerifiedPaymentEvent>;
  lookup(reference: string): Promise<VerifiedPaymentEvent>;
}

export type VerifiedPaymentEvent = {
  provider: string;
  reference: string;
  productId: string;
  credits: number;
  amountCents: number;
  currency: string;
  status: 'paid' | 'failed' | 'refunded';
  occurredAt: string;
};
```

`billing-worker` never imports provider SDK secrets into the Flutter app. A
future `payment-webhook` function (or an action on `billing-worker`) verifies the
signature before touching the database.

## Purchase state machine

`public.credit_purchases` already supports:

```
pending ──verified──▶ verified
   │                    │
   └──failed            └──refunded
```

Recommended flow:

1. **Intent.** Authenticated request names a pack ID. The server loads the pack,
   confirms `is_available`, and creates a `pending` row with an idempotency key
   (for example `purchase-intent:<uid>:<clientKey>`).
2. **Checkout.** The server calls the provider with the server price and stores
   `provider` and `provider_reference`.
3. **Webhook.** The provider calls the function. The function verifies the
   signature, loads the pending row by provider reference, and compares product,
   credits, amount and currency.
4. **Grant.** In one transaction: mark the purchase `verified`, then call
   `billing_apply_credit` with kind `purchase` and key
   `purchase:<provider>:<reference>`. The unique ledger key makes a duplicate
   webhook harmless.
5. **Already verified.** A repeated event returns the existing row and does not
   grant again.
6. **Failure/refund.** Mark the purchase `failed` or `refunded`. Refunding a
   delivered purchase needs a deliberate adjustment policy; do not silently
   remove credits that may already be spent.

## Plan subscriptions

A paid plan should follow the same pattern with `subscriptions`:

- verify the provider event before changing `plan_id`,
- store `provider` and `provider_reference`,
- set `is_demo = false`,
- set `current_period_start/end` from the provider event,
- grant the plan allowance with `plan_allocation` and a key that includes the
  provider period, for example `plan:<provider>:<subscription>:<period>`.

Demo activation and paid activation must remain distinguishable. The UI already
reads `is_demo` from the subscription; keep showing “Demo mode” for demo rows.

## API surface to add later

| Action | Purpose |
| --- | --- |
| `purchase-intent` | create a pending purchase and return a checkout URL |
| `purchase-status` | report a pending/verified purchase to the app |
| `payment-webhook` | verify and apply provider events (no Firebase user) |

The webhook must authenticate with the provider signature, not a Firebase token,
and must not accept a body that claims credits without a matching paid event.

## Migration checklist

- [ ] Choose a provider and configure products in its dashboard.
- [ ] Fill `price_cents`, `currency` and `provider_product_ids`.
- [ ] Set `credit_packs.is_available = true` only for sellable packs.
- [ ] Implement signature verification and replay protection.
- [ ] Add server-side product/amount validation.
- [ ] Test duplicate webhooks, out-of-order events and refunds.
- [ ] Confirm `purchasesAvailable` only turns true when the server can actually
      complete a purchase.
- [ ] Disable demo upgrades for production.
- [ ] Update the purchase screen copy and remove “not available”.
- [ ] Add end-to-end tests with provider sandbox credentials.

Until all of that exists, the app must keep saying that purchases are not
available. That is the honest state, not a missing button.
