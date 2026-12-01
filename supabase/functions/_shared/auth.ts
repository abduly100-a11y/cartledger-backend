// =============================================================================
// CARTLEDGER — EDGE FUNCTIONS SHARED: AUTH & CLIENT FACTORY
// =============================================================================

import { createClient, SupabaseClient, User } from "https://esm.sh/@supabase/supabase-js@2.45.4";
import { errorResponse } from "./errors.ts";

export interface AuthContext {
  user: User;
  token: string;
  userClient: SupabaseClient;
}

export async function requireAuthUser(req: Request): Promise<AuthContext | Response> {
  const authHeader = req.headers.get("Authorization");
  if (!authHeader || !authHeader.startsWith("Bearer ")) {
    return errorResponse("UNAUTHORIZED", "Missing or invalid authorization header", 401);
  }

  const token = authHeader.replace("Bearer ", "").trim();
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY");

  if (!supabaseUrl || !supabaseAnonKey) {
    return errorResponse("SERVER_CONFIG_ERROR", "Supabase environment variables not configured", 500);
  }

  // Create user-scoped client inheriting the caller's JWT
  const userClient = createClient(supabaseUrl, supabaseAnonKey, {
    global: {
      headers: {
        Authorization: `Bearer ${token}`,
      },
    },
    auth: {
      persistSession: false,
      autoRefreshToken: false,
    },
  });

  const { data: { user }, error } = await userClient.auth.getUser();

  if (error || !user) {
    return errorResponse("UNAUTHORIZED", "Invalid or expired session token", 401);
  }

  return {
    user,
    token,
    userClient,
  };
}

export function createServiceRoleClient(): SupabaseClient {
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

  if (!supabaseUrl || !serviceKey) {
    throw new Error("SUPABASE_SERVICE_ROLE_KEY or SUPABASE_URL missing from environment");
  }

  return createClient(supabaseUrl, serviceKey, {
    auth: {
      persistSession: false,
      autoRefreshToken: false,
    },
  });
}
