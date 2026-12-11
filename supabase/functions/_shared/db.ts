import { createClient, type SupabaseClient } from "npm:@supabase/supabase-js@2.120.0";
import { config } from "./config.ts";

let client: SupabaseClient | null = null;

/** Service-role client. It never leaves the Edge Function runtime. */
export function serviceClient(): SupabaseClient {
  if (!client) {
    client = createClient(config.supabaseUrl, config.serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
      global: {
        headers: { "X-Client-Info": "stillcraft-generation-worker" },
      },
    });
  }
  return client;
}
