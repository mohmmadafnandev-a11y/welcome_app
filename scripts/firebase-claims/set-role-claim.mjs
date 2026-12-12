#!/usr/bin/env node
/**
 * Supabase third-party auth needs every Firebase user to carry the custom claim
 * `role: "authenticated"`. Firebase ID tokens do not include it by default.
 *
 * This script merges that claim into every existing user. New users are covered
 * by the blocking functions in firebase/functions (preferred) or an onCreate
 * function plus a rerun of this script.
 *
 * Credentials (never commit them):
 *   FIREBASE_SERVICE_ACCOUNT=/absolute/path/service-account.json
 * or Application Default Credentials (`gcloud auth application-default login`).
 *
 * Usage:
 *   npm install
 *   npm run dry-run
 *   npm run apply
 */
import { readFileSync } from "node:fs";
import { applicationDefault, cert, initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";

const apply = process.argv.includes("--apply");
const serviceAccountPath = process.env.FIREBASE_SERVICE_ACCOUNT;

if (!apply) {
  console.log("DRY RUN. Re-run with --apply to write the claim.");
}

let credential;
if (serviceAccountPath) {
  credential = cert(JSON.parse(readFileSync(serviceAccountPath, "utf8")));
} else {
  credential = applicationDefault();
}

initializeApp({ credential });
const auth = getAuth();

let nextPageToken;
let users = 0;
let updated = 0;
let failed = 0;

do {
  const page = await auth.listUsers(1000, nextPageToken);
  nextPageToken = page.pageToken;

  for (const user of page.users) {
    users++;
    const claims = { ...(user.customClaims ?? {}), role: "authenticated" };
    if (user.customClaims?.role === "authenticated") continue;

    if (!apply) {
      updated++;
      continue;
    }

    try {
      await auth.setCustomUserClaims(user.uid, claims);
      updated++;
    } catch (error) {
      failed++;
      console.error(`Could not update user ${user.uid}: ${error.code ?? "error"}`);
    }
  }
} while (nextPageToken);

console.log(
  `${apply ? "Updated" : "Would update"} ${updated} of ${users} users; ` +
    `${failed} failed. Existing claims were preserved.`,
);
if (failed > 0) process.exitCode = 1;
console.log(
  "Users must refresh their ID token (relaunch or sign in again) before the " +
    "claim appears. The app force-refreshes the token after sign-in.",
);
