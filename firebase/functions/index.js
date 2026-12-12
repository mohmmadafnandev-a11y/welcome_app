/**
 * Firebase blocking functions that add the Supabase role claim synchronously.
 *
 * Requires Firebase Authentication with Identity Platform (Blaze plan).
 * Deploy with:
 *   firebase deploy --only functions
 *
 * If Identity Platform is unavailable, do not deploy this file. Use the admin
 * script in scripts/firebase-claims instead and document the first-token delay.
 */
const { beforeUserCreated, beforeUserSignedIn } = require("firebase-functions/v2/identity");

const claims = { role: "authenticated" };

exports.beforecreated = beforeUserCreated(() => ({ customClaims: claims }));
exports.beforesignedin = beforeUserSignedIn(() => ({ customClaims: claims }));
