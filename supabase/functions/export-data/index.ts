// =============================================================================
// CARTLEDGER — EDGE FUNCTION: EXPORT-DATA
// =============================================================================

import { handleCors, jsonResponse, errorResponse } from "../_shared/errors.ts";
import { requireAuthUser } from "../_shared/auth.ts";

function escapeCsvField(val: unknown): string {
  if (val === null || val === undefined) return "";
  const str = String(val);
  if (str.includes(",") || str.includes('"') || str.includes("\n") || str.includes("\r")) {
    return `"${str.replace(/"/g, '""')}"`;
  }
  return str;
}

function convertToCsv(rows: Record<string, unknown>[]): string {
  if (rows.length === 0) return "";
  const headers = Object.keys(rows[0]);
  const headerLine = headers.map(escapeCsvField).join(",");
  const dataLines = rows.map((r) => headers.map((h) => escapeCsvField(r[h])).join(","));
  // Return UTF-8 BOM + CSV lines (RFC 4180)
  return "\uFEFF" + [headerLine, ...dataLines].join("\r\n");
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
  const { user, userClient } = authResult;

  let body: {
    export_type?: "receipts" | "items" | "products" | "summary";
    format?: "csv" | "json";
    start?: string;
    end?: string;
    category?: string;
    merchant?: string;
  };

  try {
    body = await req.json();
  } catch {
    return errorResponse("INVALID_JSON", "Request body must be valid JSON", 400);
  }

  const exportType = body.export_type || "receipts";
  const format = body.format || "csv";
  const start = body.start;
  const end = body.end;
  const category = body.category;
  const merchant = body.merchant;

  try {
    let rawRows: Record<string, unknown>[] = [];

    // 2. Query user data strictly through userClient (RLS applies)
    if (exportType === "receipts") {
      let query = userClient
        .from("receipts")
        .select(`
          id, merchant_name, purchase_date, purchase_time, receipt_number,
          subtotal, tax, discount_total, deposit_total, total, currency,
          payment_method, source, review_status, has_math_discrepancy, discrepancy_amount,
          created_at
        `)
        .order("purchase_date", { ascending: false });

      if (start) query = query.gte("purchase_date", start);
      if (end) query = query.lte("purchase_date", end);
      if (merchant) query = query.ilike("merchant_name", `%${merchant}%`);

      const { data, error } = await query;
      if (error) throw error;
      rawRows = data || [];
    } else if (exportType === "items") {
      let query = userClient
        .from("items")
        .select(`
          id, receipt_id, original_name, normalized_name, brand, category,
          quantity, unit, unit_price, discount, line_total, base_unit, base_quantity,
          price_per_base_unit, is_tax_deductible, warranty_expiry,
          receipts!inner (
            merchant_name, purchase_date, currency, review_status
          )
        `)
        .order("created_at", { ascending: false });

      if (category) query = query.eq("category", category);
      if (start) query = query.gte("receipts.purchase_date", start);
      if (end) query = query.lte("receipts.purchase_date", end);

      const { data, error } = await query;
      if (error) throw error;

      rawRows = (data || []).map((row) => {
        const r = row.receipts as unknown as { merchant_name: string; purchase_date: string; currency: string; review_status: string };
        return {
          item_id: row.id,
          receipt_id: row.receipt_id,
          merchant_name: r?.merchant_name,
          purchase_date: r?.purchase_date,
          currency: r?.currency,
          original_name: row.original_name,
          brand: row.brand,
          category: row.category,
          quantity: row.quantity,
          unit: row.unit,
          unit_price: row.unit_price,
          discount: row.discount,
          line_total: row.line_total,
          base_unit: row.base_unit,
          price_per_base_unit: row.price_per_base_unit,
          is_tax_deductible: row.is_tax_deductible,
          warranty_expiry: row.warranty_expiry,
        };
      });
    } else if (exportType === "products") {
      const { data, error } = await userClient
        .from("products")
        .select(`
          id, display_name, brand, category, package_size, package_unit, unit_dimension, barcode, created_at
        `)
        .order("display_name", { ascending: true });

      if (error) throw error;
      rawRows = data || [];
    } else if (exportType === "summary") {
      // Summary uses confirmed receipts only
      const startDate = start || "2000-01-01";
      const endDate = end || "2100-01-01";
      const { data, error } = await userClient.rpc("get_dashboard_metrics", {
        p_start: startDate,
        p_end: endDate,
        p_granularity: "month",
      });

      if (error) throw error;
      rawRows = [
        {
          total_spend: data.total_spend,
          receipt_count: data.receipt_count,
          item_count: data.item_count,
          average_receipt_total: data.average_receipt_total,
          currency: data.currency,
          time_window: `${startDate} to ${endDate}`,
        },
      ];
    }

    // 3. Format Data
    let fileContent: string;
    let mimeType: string;
    let fileExtension: string;

    if (format === "json") {
      fileContent = JSON.stringify(rawRows, null, 2);
      mimeType = "application/json";
      fileExtension = "json";
    } else {
      fileContent = convertToCsv(rawRows);
      mimeType = "text/csv; charset=utf-8";
      fileExtension = "csv";
    }

    // 4. Upload to exports bucket
    const exportId = crypto.randomUUID();
    const objectPath = `${user.id}/${exportId}.${fileExtension}`;

    const { error: uploadError } = await userClient
      .storage
      .from("exports")
      .upload(objectPath, new Blob([fileContent], { type: mimeType }), {
        contentType: mimeType,
        upsert: true,
      });

    if (uploadError) {
      throw uploadError;
    }

    // 5. Generate Signed Download URL (valid 15 minutes)
    const { data: signedUrlData, error: signedUrlError } = await userClient
      .storage
      .from("exports")
      .createSignedUrl(objectPath, 900); // 15 mins

    if (signedUrlError || !signedUrlData) {
      throw signedUrlError || new Error("Failed to create signed export URL");
    }

    return jsonResponse({
      export_id: exportId,
      download_url: signedUrlData.signedUrl,
      row_count: rawRows.length,
      format,
      expires_in_seconds: 900,
    });
  } catch (err: unknown) {
    console.error("Export failure:", (err as Error).message);
    return errorResponse("EXPORT_FAILED", (err as Error).message || "Failed to generate export", 500);
  }
});
