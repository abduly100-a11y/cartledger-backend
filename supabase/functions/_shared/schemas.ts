// =============================================================================
// CARTLEDGER — EDGE FUNCTIONS SHARED: SCHEMAS & VALIDATORS
// =============================================================================

import { z } from "https://esm.sh/zod@3.23.8";

export const ALLOWED_CATEGORIES = [
  "Produce", "Dairy", "Meat & Seafood", "Bakery", "Frozen", "Pantry",
  "Snacks", "Beverages", "Household", "Personal Care", "Electronics",
  "Apparel", "Pharmacy & Health", "Other"
] as const;

export const ALLOWED_UNITS = [
  "each", "lb", "oz", "g", "kg", "fl_oz", "gal", "ml", "l"
] as const;

export const CATEGORY_GROUPS: Record<string, string[]> = {
  "Groceries": [
    "Produce", "Dairy", "Meat & Seafood", "Bakery", "Frozen", "Pantry", "Snacks", "Beverages"
  ],
  "Household & Personal": [
    "Household", "Personal Care", "Pharmacy & Health"
  ],
  "Durables": [
    "Electronics", "Apparel"
  ],
  "Other": [
    "Other"
  ]
};

// -----------------------------------------------------------------------------
// RECEIPT EXTRACTION SCHEMAS (ZOD)
// -----------------------------------------------------------------------------

export const ExtractedItemSchema = z.object({
  original_name: z.string().min(1),
  normalized_name: z.string().min(1),
  brand: z.string().nullable().optional(),
  category: z.enum(ALLOWED_CATEGORIES).default("Other"),
  quantity: z.number().positive().default(1),
  unit: z.enum(ALLOWED_UNITS).default("each"),
  unit_price: z.number().nullable().optional(),
  discount: z.number().min(0).default(0),
  line_total: z.number(),
  package_size: z.number().positive().nullable().optional(),
  package_unit: z.enum(ALLOWED_UNITS).nullable().optional(),
  unit_dimension: z.enum(["count", "mass", "volume"]).nullable().optional(),
  confidence_score: z.number().min(0).max(1).default(0.95),
  low_confidence_fields: z.array(z.string()).default([]),
});

export const ExtractedReceiptSchema = z.object({
  merchant_name: z.string().default("Unknown Merchant"),
  merchant_address: z.string().nullable().optional(),
  store_location: z.string().nullable().optional(),
  purchase_date: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, "Must be YYYY-MM-DD").nullable().optional(),
  purchase_time: z.string().regex(/^\d{2}:\d{2}(:\d{2})?$/, "Must be HH:MM").nullable().optional(),
  receipt_number: z.string().nullable().optional(),
  subtotal: z.number().nullable().optional(),
  tax: z.number().min(0).nullable().optional(),
  discount_total: z.number().min(0).default(0),
  deposit_total: z.number().min(0).default(0),
  total: z.number().default(0),
  currency: z.string().length(3).default("USD"),
  payment_method: z.string().nullable().optional(),
  items: z.array(ExtractedItemSchema).min(1),
});

export type ExtractedReceipt = z.infer<typeof ExtractedReceiptSchema>;
export type ExtractedItem = z.infer<typeof ExtractedItemSchema>;

// -----------------------------------------------------------------------------
// GEMINI JSON SCHEMA FOR RECEIPT EXTRACTION
// -----------------------------------------------------------------------------
export const GEMINI_RECEIPT_EXTRACTION_SCHEMA = {
  type: "OBJECT",
  properties: {
    merchant_name: { type: "STRING" },
    merchant_address: { type: "STRING", nullable: true },
    store_location: { type: "STRING", nullable: true },
    purchase_date: { type: "STRING", description: "YYYY-MM-DD format only", nullable: true },
    purchase_time: { type: "STRING", description: "HH:MM format only", nullable: true },
    receipt_number: { type: "STRING", nullable: true },
    subtotal: { type: "NUMBER", nullable: true },
    tax: { type: "NUMBER", nullable: true },
    discount_total: { type: "NUMBER", description: "Receipt-level discounts as positive number" },
    deposit_total: { type: "NUMBER", description: "Bottle/bag deposits" },
    total: { type: "NUMBER" },
    currency: { type: "STRING", description: "3-letter ISO code e.g. USD, EUR" },
    payment_method: { type: "STRING", nullable: true },
    items: {
      type: "ARRAY",
      items: {
        type: "OBJECT",
        properties: {
          original_name: { type: "STRING" },
          normalized_name: { type: "STRING" },
          brand: { type: "STRING", nullable: true },
          category: {
            type: "STRING",
            enum: ALLOWED_CATEGORIES,
          },
          quantity: { type: "NUMBER" },
          unit: {
            type: "STRING",
            enum: ALLOWED_UNITS,
          },
          unit_price: { type: "NUMBER", nullable: true },
          discount: { type: "NUMBER", description: "Line discount as positive number" },
          line_total: { type: "NUMBER", description: "Actual charged amount after line discount" },
          package_size: { type: "NUMBER", nullable: true },
          package_unit: { type: "STRING", enum: ALLOWED_UNITS, nullable: true },
          unit_dimension: { type: "STRING", enum: ["count", "mass", "volume"], nullable: true },
          confidence_score: { type: "NUMBER", description: "Between 0.0 and 1.0" },
          low_confidence_fields: {
            type: "ARRAY",
            items: { type: "STRING" },
          },
        },
        required: ["original_name", "normalized_name", "category", "quantity", "unit", "discount", "line_total", "confidence_score"],
      },
    },
  },
  required: ["merchant_name", "discount_total", "deposit_total", "total", "currency", "items"],
};

// -----------------------------------------------------------------------------
// ASK MY RECEIPTS INTENT SCHEMAS
// -----------------------------------------------------------------------------

export const IntentClassificationSchema = z.discriminatedUnion("intent", [
  z.object({
    intent: z.literal("spend_summary"),
    parameters: z.object({
      start: z.string().regex(/^\d{4}-\d{2}-\d{2}$/),
      end: z.string().regex(/^\d{4}-\d{2}-\d{2}$/),
      category: z.string().optional(),
      category_group: z.string().optional(),
      merchant: z.string().optional(),
    }),
  }),
  z.object({
    intent: z.literal("product_price_lookup"),
    parameters: z.object({
      product_query: z.string().min(1),
      start: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional(),
      end: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional(),
    }),
  }),
  z.object({
    intent: z.literal("top_ranking"),
    parameters: z.object({
      entity: z.enum(["product", "merchant", "category"]),
      metric: z.enum(["spend", "frequency"]),
      start: z.string().regex(/^\d{4}-\d{2}-\d{2}$/),
      end: z.string().regex(/^\d{4}-\d{2}-\d{2}$/),
      limit: z.number().int().min(1).max(10).default(5),
    }),
  }),
  z.object({
    intent: z.literal("receipt_lookup"),
    parameters: z.object({
      merchant: z.string().optional(),
      start: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional(),
      end: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional(),
    }),
  }),
  z.object({
    intent: z.literal("unsupported"),
    parameters: z.object({
      reason: z.string(),
    }),
  }),
]);

export type ClassifiedIntent = z.infer<typeof IntentClassificationSchema>;

export const GEMINI_INTENT_SCHEMA = {
  type: "OBJECT",
  properties: {
    intent: {
      type: "STRING",
      enum: ["spend_summary", "product_price_lookup", "top_ranking", "receipt_lookup", "unsupported"],
    },
    parameters: {
      type: "OBJECT",
      properties: {
        start: { type: "STRING", description: "YYYY-MM-DD" },
        end: { type: "STRING", description: "YYYY-MM-DD" },
        category: { type: "STRING" },
        category_group: { type: "STRING", enum: ["Groceries", "Household & Personal", "Durables", "Other"] },
        merchant: { type: "STRING" },
        product_query: { type: "STRING" },
        entity: { type: "STRING", enum: ["product", "merchant", "category"] },
        metric: { type: "STRING", enum: ["spend", "frequency"] },
        limit: { type: "INTEGER" },
        reason: { type: "STRING" },
      },
    },
  },
  required: ["intent", "parameters"],
};
