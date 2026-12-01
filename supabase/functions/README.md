# CartLedger — Supabase Edge Functions Deployment Guide

## Prerequisites & Secrets Setup

Before deploying the Edge Functions, set the required environment secrets in your Supabase project:

```bash
# 1. Set Google Gemini API Key and Model
supabase secrets set GEMINI_API_KEY="your-gemini-api-key-here"
supabase secrets set GEMINI_MODEL="gemini-2.0-flash"

# 2. (Optional) Set Inbound Email Signing Secret when activating email parsing
# supabase secrets set INBOUND_EMAIL_SIGNING_SECRET="your-signing-secret"
```

> **Note:** `SUPABASE_URL`, `SUPABASE_ANON_KEY`, and `SUPABASE_SERVICE_ROLE_KEY` are automatically populated by Supabase Edge Runtime.

---

## Deploying Functions

Deploy each function with standard JWT verification enabled:

```bash
# Deploy all Edge Functions
supabase functions deploy process-receipt --no-verify-jwt=false
supabase functions deploy ask-receipts --no-verify-jwt=false
supabase functions deploy export-data --no-verify-jwt=false
supabase functions deploy delete-account --no-verify-jwt=false
supabase functions deploy inbound-email --no-verify-jwt=false
```

---

## Edge Function Endpoints & Payloads

### 1. `POST /functions/v1/process-receipt`
Extracts line items, validates math discrepancy, and checks duplicates.
* **Headers:** `Authorization: Bearer <user_jwt>`, `Content-Type: application/json`
* **Body:**
  ```json
  {
    "receipt_id": "9b1deb4d-3b7d-4bad-9bdd-2b0d7b3dcb6d"
  }
  ```

### 2. `POST /functions/v1/ask-receipts`
Grounded natural language Q&A over confirmed purchases.
* **Headers:** `Authorization: Bearer <user_jwt>`, `Content-Type: application/json`
* **Body:**
  ```json
  {
    "conversation_id": "c8b4181a-6d1a-42c2-8742-83b4001d8121",
    "question": "How much did I spend on groceries last month?"
  }
  ```

### 3. `POST /functions/v1/export-data`
Generates a downloadable CSV or JSON export file valid for 15 minutes.
* **Headers:** `Authorization: Bearer <user_jwt>`, `Content-Type: application/json`
* **Body:**
  ```json
  {
    "export_type": "items",
    "format": "csv",
    "start": "2026-01-01",
    "end": "2026-11-30"
  }
  ```

### 4. `POST /functions/v1/delete-account`
Permanently purges all files in `receipts` and `exports` storage buckets, then deletes the user account.
* **Headers:** `Authorization: Bearer <user_jwt>`, `Content-Type: application/json`
* **Body:**
  ```json
  {
    "confirm": "DELETE"
  }
  ```
