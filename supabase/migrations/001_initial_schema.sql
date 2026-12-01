-- =============================================================================
-- CARTLEDGER — MIGRATION 001: INITIAL SCHEMA
-- =============================================================================
-- Description: Core tables, check constraints, updated_at triggers, indexes,
--              and strict cross-reference Row Level Security (RLS) policies.
-- Engine: PostgreSQL 15+ (Supabase)
-- =============================================================================

-- 1. EXTENSIONS
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pg_trgm";

-- 2. UPDATED_AT TRIGGER FUNCTION
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$;

-- =============================================================================
-- 3. TABLES
-- =============================================================================

-- 3.1 PROFILES
CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    email TEXT NOT NULL,
    full_name TEXT,
    preferred_currency CHAR(3) NOT NULL DEFAULT 'USD',
    timezone TEXT NOT NULL DEFAULT 'America/New_York',
    onboarding_completed BOOLEAN NOT NULL DEFAULT FALSE,
    notifications_enabled BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TRIGGER trg_profiles_updated_at
    BEFORE UPDATE ON public.profiles
    FOR EACH ROW
    EXECUTE FUNCTION public.set_updated_at();

-- 3.2 RECEIPTS
CREATE TABLE IF NOT EXISTS public.receipts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    merchant_name TEXT NOT NULL DEFAULT 'Unknown Merchant',
    merchant_normalized TEXT GENERATED ALWAYS AS (lower(btrim(merchant_name))) STORED,
    merchant_address TEXT,
    store_location TEXT,
    purchase_date DATE NOT NULL DEFAULT CURRENT_DATE,
    purchase_time TIME,
    receipt_number TEXT,
    subtotal NUMERIC(12,2),
    tax NUMERIC(12,2),
    discount_total NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (discount_total >= 0),
    deposit_total NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (deposit_total >= 0),
    total NUMERIC(12,2) NOT NULL DEFAULT 0,
    currency CHAR(3) NOT NULL DEFAULT 'USD',
    payment_method TEXT,
    source TEXT NOT NULL CHECK (source IN ('camera', 'gallery', 'pdf', 'manual', 'email')),
    file_paths TEXT[] NOT NULL DEFAULT '{}',
    extraction_status TEXT NOT NULL DEFAULT 'none' CHECK (extraction_status IN ('none', 'queued', 'processing', 'extracted', 'failed')),
    extraction_error TEXT,
    review_status TEXT NOT NULL DEFAULT 'draft' CHECK (review_status IN ('draft', 'needs_review', 'confirmed')),
    has_math_discrepancy BOOLEAN NOT NULL DEFAULT FALSE,
    discrepancy_amount NUMERIC(12,2),
    file_hash TEXT,
    content_fingerprint TEXT,
    duplicate_of_receipt_id UUID REFERENCES public.receipts(id) ON DELETE SET NULL,
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TRIGGER trg_receipts_updated_at
    BEFORE UPDATE ON public.receipts
    FOR EACH ROW
    EXECUTE FUNCTION public.set_updated_at();

-- 3.3 PRODUCTS
CREATE TABLE IF NOT EXISTS public.products (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    normalized_name TEXT NOT NULL,
    display_name TEXT NOT NULL,
    brand TEXT,
    category TEXT NOT NULL DEFAULT 'Other' CHECK (category IN (
        'Produce', 'Dairy', 'Meat & Seafood', 'Bakery', 'Frozen', 'Pantry',
        'Snacks', 'Beverages', 'Household', 'Personal Care', 'Electronics',
        'Apparel', 'Pharmacy & Health', 'Other'
    )),
    package_size NUMERIC(12,4),
    package_unit TEXT CHECK (package_unit IS NULL OR package_unit IN ('each', 'lb', 'oz', 'g', 'kg', 'fl_oz', 'gal', 'ml', 'l')),
    unit_dimension TEXT CHECK (unit_dimension IS NULL OR unit_dimension IN ('count', 'mass', 'volume')),
    barcode TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TRIGGER trg_products_updated_at
    BEFORE UPDATE ON public.products
    FOR EACH ROW
    EXECUTE FUNCTION public.set_updated_at();

-- 3.4 ITEMS
CREATE TABLE IF NOT EXISTS public.items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    receipt_id UUID NOT NULL REFERENCES public.receipts(id) ON DELETE CASCADE,
    product_id UUID REFERENCES public.products(id) ON DELETE SET NULL,
    original_name TEXT NOT NULL,
    normalized_name TEXT NOT NULL,
    brand TEXT,
    category TEXT NOT NULL DEFAULT 'Other' CHECK (category IN (
        'Produce', 'Dairy', 'Meat & Seafood', 'Bakery', 'Frozen', 'Pantry',
        'Snacks', 'Beverages', 'Household', 'Personal Care', 'Electronics',
        'Apparel', 'Pharmacy & Health', 'Other'
    )),
    quantity NUMERIC(12,4) NOT NULL DEFAULT 1 CHECK (quantity > 0),
    unit TEXT NOT NULL DEFAULT 'each' CHECK (unit IN ('each', 'lb', 'oz', 'g', 'kg', 'fl_oz', 'gal', 'ml', 'l')),
    unit_price NUMERIC(12,4),
    discount NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (discount >= 0),
    line_total NUMERIC(12,2) NOT NULL,
    base_unit TEXT CHECK (base_unit IS NULL OR base_unit IN ('each', '100g', '100ml')),
    base_quantity NUMERIC(14,4),
    price_per_base_unit NUMERIC(12,4),
    confidence_score NUMERIC(4,3) CHECK (confidence_score IS NULL OR (confidence_score BETWEEN 0 AND 1)),
    low_confidence_fields TEXT[] NOT NULL DEFAULT '{}',
    is_tax_deductible BOOLEAN NOT NULL DEFAULT FALSE,
    warranty_expiry DATE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TRIGGER trg_items_updated_at
    BEFORE UPDATE ON public.items
    FOR EACH ROW
    EXECUTE FUNCTION public.set_updated_at();

-- 3.5 CHAT HISTORY
CREATE TABLE IF NOT EXISTS public.chat_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    conversation_id UUID NOT NULL,
    role TEXT NOT NULL CHECK (role IN ('user', 'assistant')),
    message TEXT NOT NULL,
    metadata JSONB NOT NULL DEFAULT '{}',
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- 3.6 WEBHOOK SETTINGS
CREATE TABLE IF NOT EXISTS public.webhook_settings (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL UNIQUE DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    provider TEXT NOT NULL DEFAULT 'inbound_email',
    inbound_alias TEXT UNIQUE,
    enabled BOOLEAN NOT NULL DEFAULT FALSE,
    configuration JSONB NOT NULL DEFAULT '{}',
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TRIGGER trg_webhook_settings_updated_at
    BEFORE UPDATE ON public.webhook_settings
    FOR EACH ROW
    EXECUTE FUNCTION public.set_updated_at();

-- =============================================================================
-- 4. AUTH TRIGGER (HANDLE_NEW_USER)
-- =============================================================================
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    INSERT INTO public.profiles (
        id,
        email,
        full_name,
        preferred_currency,
        timezone,
        onboarding_completed,
        notifications_enabled
    ) VALUES (
        NEW.id,
        COALESCE(NEW.email, ''),
        NEW.raw_user_meta_data->>'full_name',
        COALESCE(NEW.raw_user_meta_data->>'preferred_currency', 'USD'),
        COALESCE(NEW.raw_user_meta_data->>'timezone', 'America/New_York'),
        FALSE,
        TRUE
    );

    INSERT INTO public.webhook_settings (
        user_id,
        provider,
        enabled
    ) VALUES (
        NEW.id,
        'inbound_email',
        FALSE
    );

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW
    EXECUTE FUNCTION public.handle_new_user();

-- =============================================================================
-- 5. INDEXES
-- =============================================================================

-- Receipts indexes
CREATE INDEX IF NOT EXISTS idx_receipts_user_review_date
    ON public.receipts (user_id, review_status, purchase_date DESC);

CREATE INDEX IF NOT EXISTS idx_receipts_user_merchant_norm
    ON public.receipts (user_id, merchant_normalized);

CREATE INDEX IF NOT EXISTS idx_receipts_user_file_hash
    ON public.receipts (user_id, file_hash);

CREATE INDEX IF NOT EXISTS idx_receipts_user_content_fingerprint
    ON public.receipts (user_id, content_fingerprint);

CREATE INDEX IF NOT EXISTS idx_receipts_merchant_name_trgm
    ON public.receipts USING gin (merchant_name gin_trgm_ops);

-- Products indexes (Postgres 15+ NULLS NOT DISTINCT for catalog identity)
CREATE UNIQUE INDEX IF NOT EXISTS idx_products_identity
    ON public.products (user_id, normalized_name, brand, package_size, package_unit)
    NULLS NOT DISTINCT;

CREATE INDEX IF NOT EXISTS idx_products_display_name_trgm
    ON public.products USING gin (display_name gin_trgm_ops);

-- Items indexes
CREATE INDEX IF NOT EXISTS idx_items_user_receipt
    ON public.items (user_id, receipt_id);

CREATE INDEX IF NOT EXISTS idx_items_user_product
    ON public.items (user_id, product_id);

CREATE INDEX IF NOT EXISTS idx_items_user_category
    ON public.items (user_id, category);

CREATE INDEX IF NOT EXISTS idx_items_normalized_name_trgm
    ON public.items USING gin (normalized_name gin_trgm_ops);

-- Chat history indexes
CREATE INDEX IF NOT EXISTS idx_chat_history_user_convo_created
    ON public.chat_history (user_id, conversation_id, created_at ASC);

-- =============================================================================
-- 6. ROW LEVEL SECURITY (RLS) POLICIES
-- =============================================================================

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.receipts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.chat_history ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.webhook_settings ENABLE ROW LEVEL SECURITY;

-- 6.1 PROFILES POLICIES
CREATE POLICY profiles_select_own ON public.profiles
    FOR SELECT TO authenticated
    USING (auth.uid() = id);

CREATE POLICY profiles_update_own ON public.profiles
    FOR UPDATE TO authenticated
    USING (auth.uid() = id)
    WITH CHECK (auth.uid() = id);

-- 6.2 RECEIPTS POLICIES
CREATE POLICY receipts_select_own ON public.receipts
    FOR SELECT TO authenticated
    USING (auth.uid() = user_id);

CREATE POLICY receipts_insert_own ON public.receipts
    FOR INSERT TO authenticated
    WITH CHECK (
        auth.uid() = user_id AND
        (duplicate_of_receipt_id IS NULL OR EXISTS (
            SELECT 1 FROM public.receipts r
            WHERE r.id = duplicate_of_receipt_id AND r.user_id = auth.uid()
        ))
    );

CREATE POLICY receipts_update_own ON public.receipts
    FOR UPDATE TO authenticated
    USING (auth.uid() = user_id)
    WITH CHECK (
        auth.uid() = user_id AND
        (duplicate_of_receipt_id IS NULL OR EXISTS (
            SELECT 1 FROM public.receipts r
            WHERE r.id = duplicate_of_receipt_id AND r.user_id = auth.uid()
        ))
    );

CREATE POLICY receipts_delete_own ON public.receipts
    FOR DELETE TO authenticated
    USING (auth.uid() = user_id);

-- 6.3 PRODUCTS POLICIES
CREATE POLICY products_select_own ON public.products
    FOR SELECT TO authenticated
    USING (auth.uid() = user_id);

CREATE POLICY products_insert_own ON public.products
    FOR INSERT TO authenticated
    WITH CHECK (auth.uid() = user_id);

CREATE POLICY products_update_own ON public.products
    FOR UPDATE TO authenticated
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

CREATE POLICY products_delete_own ON public.products
    FOR DELETE TO authenticated
    USING (auth.uid() = user_id);

-- 6.4 ITEMS POLICIES (With Cross-Reference Ownership Protection)
CREATE POLICY items_select_own ON public.items
    FOR SELECT TO authenticated
    USING (auth.uid() = user_id);

CREATE POLICY items_insert_own ON public.items
    FOR INSERT TO authenticated
    WITH CHECK (
        auth.uid() = user_id
        AND EXISTS (
            SELECT 1 FROM public.receipts r
            WHERE r.id = receipt_id AND r.user_id = auth.uid()
        )
        AND (
            product_id IS NULL OR EXISTS (
                SELECT 1 FROM public.products p
                WHERE p.id = product_id AND p.user_id = auth.uid()
            )
        )
    );

CREATE POLICY items_update_own ON public.items
    FOR UPDATE TO authenticated
    USING (auth.uid() = user_id)
    WITH CHECK (
        auth.uid() = user_id
        AND EXISTS (
            SELECT 1 FROM public.receipts r
            WHERE r.id = receipt_id AND r.user_id = auth.uid()
        )
        AND (
            product_id IS NULL OR EXISTS (
                SELECT 1 FROM public.products p
                WHERE p.id = product_id AND p.user_id = auth.uid()
            )
        )
    );

CREATE POLICY items_delete_own ON public.items
    FOR DELETE TO authenticated
    USING (auth.uid() = user_id);

-- 6.5 CHAT HISTORY POLICIES
CREATE POLICY chat_history_select_own ON public.chat_history
    FOR SELECT TO authenticated
    USING (auth.uid() = user_id);

CREATE POLICY chat_history_insert_own ON public.chat_history
    FOR INSERT TO authenticated
    WITH CHECK (auth.uid() = user_id);

CREATE POLICY chat_history_delete_own ON public.chat_history
    FOR DELETE TO authenticated
    USING (auth.uid() = user_id);

-- 6.6 WEBHOOK SETTINGS POLICIES
CREATE POLICY webhook_settings_select_own ON public.webhook_settings
    FOR SELECT TO authenticated
    USING (auth.uid() = user_id);

CREATE POLICY webhook_settings_update_own ON public.webhook_settings
    FOR UPDATE TO authenticated
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);
