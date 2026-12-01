// =============================================================================
// CARTLEDGER — EDGE FUNCTION: DELETE-ACCOUNT (ATOMIC PURGE)
// =============================================================================

import { handleCors, jsonResponse, errorResponse } from "../_shared/errors.ts";
import { requireAuthUser, createServiceRoleClient } from "../_shared/auth.ts";

async function purgeUserBucketObjects(
  adminClient: ReturnType<typeof createServiceRoleClient>,
  bucketName: string,
  userId: string
): Promise<void> {
  let hasMore = true;

  while (hasMore) {
    // List objects in folder (pagination limit 100)
    const { data: objects, error: listError } = await adminClient
      .storage
      .from(bucketName)
      .list(userId, { limit: 100, offset: 0 });

    if (listError) {
      throw new Error(`Failed to list storage objects in ${bucketName} for user ${userId}: ${listError.message}`);
    }

    if (!objects || objects.length === 0) {
      hasMore = false;
      break;
    }

    const pathsToDelete = objects.map((obj) => `${userId}/${obj.name}`);

    const { error: removeError } = await adminClient
      .storage
      .from(bucketName)
      .remove(pathsToDelete);

    if (removeError) {
      throw new Error(`Failed to delete files from ${bucketName}: ${removeError.message}`);
    }

    // If less than 100 were returned, folder is cleared
    if (objects.length < 100) {
      hasMore = false;
    }
  }
}

Deno.serve(async (req: Request) => {
  const cors = handleCors(req);
  if (cors) return cors;

  if (req.method !== "POST") {
    return errorResponse("METHOD_NOT_ALLOWED", "Only POST requests are allowed", 405);
  }

  // 1. Authenticate user
  const authResult = await requireAuthUser(req);
  if (authResult instanceof Response) return authResult;
  const { user } = authResult;

  let body: { confirm?: string };
  try {
    body = await req.json();
  } catch {
    return errorResponse("INVALID_JSON", "Request body must be valid JSON", 400);
  }

  if (body.confirm !== "DELETE") {
    return errorResponse("CONFIRMATION_REQUIRED", "You must provide { confirm: 'DELETE' } to permanently delete account", 400);
  }

  const adminClient = createServiceRoleClient();

  try {
    // 2. Storage Purge: Receipts & Exports with recursive pagination
    await purgeUserBucketObjects(adminClient, "receipts", user.id);
    await purgeUserBucketObjects(adminClient, "exports", user.id);

    // 3. Delete Auth User (Triggers ON DELETE CASCADE across all public tables)
    const { error: deleteUserError } = await adminClient.auth.admin.deleteUser(user.id);

    if (deleteUserError) {
      throw new Error(`Failed to delete authentication record: ${deleteUserError.message}`);
    }

    return jsonResponse({
      success: true,
      message: "Account, stored receipts, exports, and purchase records have been permanently purged.",
    });
  } catch (err: unknown) {
    console.error(`Account deletion halted for user ${user.id}:`, (err as Error).message);
    // Explicitly do not delete user if storage files failed to purge
    return errorResponse(
      "PURGE_HALTED",
      "Your account was not deleted because stored receipt files could not be safely removed. Please retry or contact support.",
      500,
      { details: (err as Error).message }
    );
  }
});
