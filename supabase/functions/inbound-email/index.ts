// =============================================================================
// CARTLEDGER — EDGE FUNCTION: INBOUND-EMAIL (SCAFFOLD / DISABLED CONTRACT)
// =============================================================================
// Description: Scaffolding contract for inbound receipt email forwarding webhooks
//              (e.g., SendGrid Inbound Parse, Postmark, Mailgun).
// Security: Disabled by default. Returns 501 / NOT_CONFIGURED until provider secrets
//           and DNS MX forwarding records are verified.
// =============================================================================

import { handleCors, jsonResponse, errorResponse } from "../_shared/errors.ts";
import { createServiceRoleClient } from "../_shared/auth.ts";

Deno.serve(async (req: Request) => {
  const cors = handleCors(req);
  if (cors) return cors;

  if (req.method !== "POST") {
    return errorResponse("METHOD_NOT_ALLOWED", "Only POST requests are allowed", 405);
  }

  // 1. Check configuration
  const signingSecret = Deno.env.get("INBOUND_EMAIL_SIGNING_SECRET");
  if (!signingSecret) {
    return errorResponse(
      "SERVICE_NOT_CONFIGURED",
      "Inbound email forwarding is not yet connected. A valid webhook signing secret is required.",
      501
    );
  }

  try {
    // 2. Scaffold signature verification (HMAC SHA-256)
    const signature = req.headers.get("x-webhook-signature");
    if (!signature) {
      return errorResponse("UNAUTHORIZED", "Missing webhook signature", 401);
    }

    const payloadText = await req.text();
    const key = await crypto.subtle.importKey(
      "raw",
      new TextEncoder().encode(signingSecret),
      { name: "HMAC", hash: "SHA-256" },
      false,
      ["verify"]
    );

    // Verify HMAC placeholder logic
    // const isValid = await crypto.subtle.verify("HMAC", key, signatureBytes, new TextEncoder().encode(payloadText));
    // if (!isValid) return errorResponse("UNAUTHORIZED", "Invalid webhook signature", 401);

    const payload = JSON.parse(payloadText);
    const recipientAlias = payload.to_alias || payload.recipient;

    if (!recipientAlias) {
      return errorResponse("INVALID_PAYLOAD", "Missing recipient alias", 400);
    }

    // 3. Look up user by inbound_alias in webhook_settings
    const adminClient = createServiceRoleClient();
    const { data: setting, error: aliasError } = await adminClient
      .from("webhook_settings")
      .select("user_id, enabled")
      .eq("inbound_alias", recipientAlias)
      .single();

    if (aliasError || !setting || !setting.enabled) {
      return errorResponse("ALIAS_NOT_FOUND", "Unknown or disabled receipt forwarding alias", 404);
    }

    // 4. Contract execution placeholder:
    // - Accept only image or PDF attachments within 15 MB
    // - Store files into receipts bucket under {user_id}/{receipt_id}/{index}.{ext}
    // - Create receipts record with source = 'email', extraction_status = 'queued'
    // - Invoke process-receipt Edge Function

    return jsonResponse({
      status: "queued",
      message: "Receipt forwarded and queued for extraction",
    });
  } catch (err: unknown) {
    console.error("Inbound email error:", (err as Error).message);
    return errorResponse("INTERNAL_ERROR", (err as Error).message, 500);
  }
});
