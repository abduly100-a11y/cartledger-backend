// =============================================================================
// CARTLEDGER — EDGE FUNCTION: ASK-RECEIPTS (GROUNDED Q&A)
// =============================================================================

import { handleCors, jsonResponse, errorResponse } from "../_shared/errors.ts";
import { requireAuthUser } from "../_shared/auth.ts";
import { GeminiService, GeminiContent } from "../_shared/gemini.ts";
import {
  IntentClassificationSchema,
  ClassifiedIntent,
  GEMINI_INTENT_SCHEMA,
  CATEGORY_GROUPS,
} from "../_shared/schemas.ts";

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

  const gemini = new GeminiService();
  if (!gemini.isConfigured()) {
    return errorResponse("AI_NOT_CONFIGURED", "Ask My Receipts requires an AI key configured in settings.", 503);
  }

  let body: { conversation_id?: string; question?: string };
  try {
    body = await req.json();
  } catch {
    return errorResponse("INVALID_JSON", "Request body must be valid JSON", 400);
  }

  const conversationId = body.conversation_id || crypto.randomUUID();
  const question = (body.question || "").trim();

  if (!question) {
    return errorResponse("EMPTY_QUESTION", "Question cannot be empty", 400);
  }
  if (question.length > 500) {
    return errorResponse("QUESTION_TOO_LONG", "Question exceeds 500 characters limit", 400);
  }

  try {
    // 2. Load user profile for currency and timezone
    const { data: profile } = await userClient
      .from("profiles")
      .select("preferred_currency, timezone")
      .eq("id", user.id)
      .single();

    const preferredCurrency = profile?.preferred_currency || "USD";
    const userTimezone = profile?.timezone || "America/New_York";

    // 3. Load recent conversation history (last 6 messages for context)
    const { data: recentHistory } = await userClient
      .from("chat_history")
      .select("role, message")
      .eq("user_id", user.id)
      .eq("conversation_id", conversationId)
      .order("created_at", { ascending: false })
      .limit(6);

    const historyMessages = (recentHistory || []).reverse();

    // 4. Classify Question Intent via Gemini (ZERO SQL GENERATION)
    const today = new Date().toISOString().split("T")[0];
    const classificationPrompt = `
You are CartLedger's intent classifier. The user is asking about their personal confirmed purchase history.
Today is ${today} in timezone ${userTimezone}.
Map relative dates (e.g. "last month", "this year", "past 30 days") to concrete YYYY-MM-DD start and end dates.
Map words like "groceries" to category_group="Groceries".
Available category groups: Groceries, Household & Personal, Durables, Other.
Classify the question into exactly one allowed intent:
1. spend_summary: Asking how much was spent over a date range, category, category_group, or merchant.
2. product_price_lookup: Asking for price, lowest store, or trend of a specific item or product.
3. top_ranking: Asking for top/most purchased products, merchants, or categories by spend or frequency.
4. receipt_lookup: Inquiring about what was bought on a specific trip or merchant.
5. unsupported: Any question unrelated to purchase ledger, or impossible to resolve with stored receipt data.
`;

    const classificationContents: GeminiContent[] = [
      ...historyMessages.map((m) => ({
        role: (m.role === "assistant" ? "model" : "user") as "user" | "model",
        parts: [{ text: m.message }],
      })),
      {
        role: "user",
        parts: [{ text: question }],
      },
    ];

    const classified = await gemini.generateStructured<ClassifiedIntent>(
      classificationContents,
      classificationPrompt,
      GEMINI_INTENT_SCHEMA,
      (data) => {
        const res = IntentClassificationSchema.safeParse(data);
        if (res.success) return { success: true, data: res.data };
        return { success: false, error: res.error };
      }
    );

    // 5. Execute Allowlisted Parameterized Query / RPC (RLS + Confirmed only + Preferred Currency only)
    let queryResult: unknown = null;
    let recordCount = 0;
    let dateWindow: { start: string; end: string } | null = null;

    if (classified.intent === "spend_summary") {
      const { start, end, category, category_group, merchant } = classified.parameters;
      dateWindow = { start, end };

      let query = userClient
        .from("items")
        .select(`
          line_total,
          category,
          receipts!inner (
            merchant_name,
            purchase_date,
            currency,
            review_status
          )
        `)
        .eq("receipts.review_status", "confirmed")
        .eq("receipts.currency", preferredCurrency)
        .gte("receipts.purchase_date", start)
        .lte("receipts.purchase_date", end);

      if (category) {
        query = query.eq("category", category);
      } else if (category_group && CATEGORY_GROUPS[category_group]) {
        query = query.in("category", CATEGORY_GROUPS[category_group]);
      }

      if (merchant) {
        query = query.ilike("receipts.merchant_name", `%${merchant}%`);
      }

      const { data, error } = await query;
      if (error) throw error;

      const items = data || [];
      recordCount = items.length;
      const totalAmount = items.reduce((acc, curr) => acc + (Number(curr.line_total) || 0), 0);

      queryResult = {
        total_spend: Number(totalAmount.toFixed(2)),
        currency: preferredCurrency,
        item_count: recordCount,
        filter: { start, end, category: category || category_group || "All", merchant: merchant || "All" },
      };
    } else if (classified.intent === "product_price_lookup") {
      const { product_query, start, end } = classified.parameters;
      dateWindow = { start: start || "all-time", end: end || today };

      const { data: products, error } = await userClient
        .from("products")
        .select(`
          id, display_name, brand, category,
          items!inner (
            line_total, quantity, unit, price_per_base_unit, base_unit,
            receipts!inner (
              merchant_name, purchase_date, currency, review_status
            )
          )
        `)
        .ilike("display_name", `%${product_query}%`)
        .eq("items.receipts.review_status", "confirmed")
        .eq("items.receipts.currency", preferredCurrency);

      if (error) throw error;

      const matchedPurchases: {
        product: string;
        store: string;
        price: number;
        base_unit_price: number | null;
        base_unit: string | null;
        date: string;
      }[] = [];

      for (const prod of products || []) {
        for (const it of (prod.items as unknown as Array<{
          line_total: number;
          quantity: number;
          price_per_base_unit: number | null;
          base_unit: string | null;
          receipts: { merchant_name: string; purchase_date: string };
        }>) || []) {
          matchedPurchases.push({
            product: prod.display_name,
            store: it.receipts.merchant_name,
            price: Number((it.line_total / it.quantity).toFixed(2)),
            base_unit_price: it.price_per_base_unit,
            base_unit: it.base_unit,
            date: it.receipts.purchase_date,
          });
        }
      }

      recordCount = matchedPurchases.length;
      queryResult = {
        query: product_query,
        purchases: matchedPurchases,
        currency: preferredCurrency,
      };
    } else if (classified.intent === "top_ranking") {
      const { entity, metric, start, end, limit } = classified.parameters;
      dateWindow = { start, end };

      if (entity === "category") {
        const { data } = await userClient.rpc("get_dashboard_metrics", {
          p_start: start,
          p_end: end,
          p_granularity: "month",
        });
        const categories = data?.category_breakdown?.slice(0, limit) || [];
        recordCount = categories.length;
        queryResult = { top_categories: categories, currency: preferredCurrency };
      } else {
        const { data: movers } = await userClient.rpc("get_price_movers", {
          p_start: start,
          p_end: end,
          p_min_purchases: 1,
        });
        queryResult = { rankings: movers, entity, metric, limit, currency: preferredCurrency };
        recordCount = 5;
      }
    } else if (classified.intent === "receipt_lookup") {
      const { merchant, start, end } = classified.parameters;
      dateWindow = { start: start || "recent", end: end || today };

      let rQuery = userClient
        .from("receipts")
        .select(`
          id, merchant_name, purchase_date, total, currency,
          items (original_name, line_total, quantity)
        `)
        .eq("review_status", "confirmed")
        .eq("currency", preferredCurrency)
        .order("purchase_date", { ascending: false })
        .limit(5);

      if (merchant) {
        rQuery = rQuery.ilike("merchant_name", `%${merchant}%`);
      }
      if (start) rQuery = rQuery.gte("purchase_date", start);
      if (end) rQuery = rQuery.lte("purchase_date", end);

      const { data, error } = await rQuery;
      if (error) throw error;
      recordCount = (data || []).length;
      queryResult = { receipts: data, currency: preferredCurrency };
    } else {
      queryResult = { message: "This question cannot be answered from your purchase ledger." };
    }

    // 6. Phrasing the Grounded Answer
    const phrasingPrompt = `
You are CartLedger's receipt assistant. Answer the user's question accurately using ONLY the provided JSON ledger query result.
Strict ground rules:
1. Always state the exact figures, the date window, and the basis ("Based on ${recordCount} confirmed purchases between ${dateWindow?.start || ""} and ${dateWindow?.end || ""}").
2. If there are 0 matching purchases, say clearly that no confirmed purchases were found in that period.
3. NEVER guess, estimate, or hallucinate purchases, prices, or store names not in the data.
4. Keep the answer concise, tabular or bulleted where appropriate.
`;

    const phrasingContents: GeminiContent[] = [
      {
        role: "user",
        parts: [
          { text: `User Question: "${question}"\n\nVerified Database Result JSON:\n${JSON.stringify(queryResult, null, 2)}` },
        ],
      },
    ];

    const answer = await gemini.generateText(phrasingContents, phrasingPrompt);

    // 7. Store Both Messages in chat_history
    const metadata = {
      intent: classified.intent,
      parameters: classified.parameters,
      date_window: dateWindow,
      record_count: recordCount,
      currency: preferredCurrency,
    };

    await userClient.from("chat_history").insert([
      {
        user_id: user.id,
        conversation_id: conversationId,
        role: "user",
        message: question,
        metadata: {},
      },
      {
        user_id: user.id,
        conversation_id: conversationId,
        role: "assistant",
        message: answer,
        metadata,
      },
    ]);

    return jsonResponse({
      conversation_id: conversationId,
      answer,
      metadata,
    });
  } catch (err: unknown) {
    console.error("Ask-receipts failure:", (err as Error).message);
    return errorResponse("PROCESSING_ERROR", (err as Error).message || "Failed to process question", 500);
  }
});
