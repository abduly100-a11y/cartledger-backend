-- =============================================================================
-- CARTLEDGER — MIGRATION 003: VIEWS & RPCS
-- =============================================================================
-- Description: Analytical views, normalization functions, and transactional RPCs
--              enforcing RLS, currency isolation, and financial math integrity.
-- Engine: PostgreSQL 15+ (Supabase)
-- =============================================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- =============================================================================
-- 1. HELPER: UNIT CONVERSION FACTORS & NORMALIZATION
-- =============================================================================

CREATE OR REPLACE FUNCTION public.calculate_item_normalization(
    p_quantity NUMERIC,
    p_unit TEXT,
    p_line_total NUMERIC,
    p_pkg_size NUMERIC DEFAULT NULL,
    p_pkg_unit TEXT DEFAULT NULL
)
RETURNS TABLE (
    base_unit TEXT,
    base_quantity NUMERIC,
    price_per_base_unit NUMERIC
)
LANGUAGE plpgsql
IMMUTABLE
SET search_path = ''
AS $$
DECLARE
    v_factor NUMERIC := NULL;
    v_pkg_factor NUMERIC := NULL;
    v_base_unit TEXT := NULL;
    v_base_quantity NUMERIC := NULL;
    v_price_per_base NUMERIC := NULL;
BEGIN
    -- Determine mass dimension
    IF p_unit IN ('g', 'kg', 'oz', 'lb') THEN
        v_base_unit := '100g';
        CASE p_unit
            WHEN 'g'  THEN v_factor := 1.0;
            WHEN 'kg' THEN v_factor := 1000.0;
            WHEN 'oz' THEN v_factor := 28.349523125;
            WHEN 'lb' THEN v_factor := 453.59237;
        END CASE;
        v_base_quantity := p_quantity * v_factor;
        IF v_base_quantity > 0 THEN
            v_price_per_base := ROUND(p_line_total / (v_base_quantity / 100.0), 4);
        END IF;

    -- Determine volume dimension
    ELSIF p_unit IN ('ml', 'l', 'fl_oz', 'gal') THEN
        v_base_unit := '100ml';
        CASE p_unit
            WHEN 'ml'    THEN v_factor := 1.0;
            WHEN 'l'     THEN v_factor := 1000.0;
            WHEN 'fl_oz' THEN v_factor := 29.5735295625;
            WHEN 'gal'   THEN v_factor := 3785.411784;
        END CASE;
        v_base_quantity := p_quantity * v_factor;
        IF v_base_quantity > 0 THEN
            v_price_per_base := ROUND(p_line_total / (v_base_quantity / 100.0), 4);
        END IF;

    -- Determine count dimension
    ELSIF p_unit = 'each' THEN
        -- If package size and unit are known, convert through package specs
        IF p_pkg_size IS NOT NULL AND p_pkg_size > 0 AND p_pkg_unit IS NOT NULL THEN
            IF p_pkg_unit IN ('g', 'kg', 'oz', 'lb') THEN
                v_base_unit := '100g';
                CASE p_pkg_unit
                    WHEN 'g'  THEN v_pkg_factor := 1.0;
                    WHEN 'kg' THEN v_pkg_factor := 1000.0;
                    WHEN 'oz' THEN v_pkg_factor := 28.349523125;
                    WHEN 'lb' THEN v_pkg_factor := 453.59237;
                END CASE;
                v_base_quantity := p_quantity * p_pkg_size * v_pkg_factor;
                IF v_base_quantity > 0 THEN
                    v_price_per_base := ROUND(p_line_total / (v_base_quantity / 100.0), 4);
                END IF;

            ELSIF p_pkg_unit IN ('ml', 'l', 'fl_oz', 'gal') THEN
                v_base_unit := '100ml';
                CASE p_pkg_unit
                    WHEN 'ml'    THEN v_pkg_factor := 1.0;
                    WHEN 'l'     THEN v_pkg_factor := 1000.0;
                    WHEN 'fl_oz' THEN v_pkg_factor := 29.5735295625;
                    WHEN 'gal'   THEN v_pkg_factor := 3785.411784;
                END CASE;
                v_base_quantity := p_quantity * p_pkg_size * v_pkg_factor;
                IF v_base_quantity > 0 THEN
                    v_price_per_base := ROUND(p_line_total / (v_base_quantity / 100.0), 4);
                END IF;

            ELSE
                v_base_unit := 'each';
                v_base_quantity := p_quantity * p_pkg_size;
                IF v_base_quantity > 0 THEN
                    v_price_per_base := ROUND(p_line_total / v_base_quantity, 4);
                END IF;
            END IF;
        ELSE
            -- Plain count
            v_base_unit := 'each';
            v_base_quantity := p_quantity;
            IF v_base_quantity > 0 THEN
                v_price_per_base := ROUND(p_line_total / v_base_quantity, 4);
            END IF;
        END IF;
    END IF;

    RETURN QUERY SELECT v_base_unit, v_base_quantity, v_price_per_base;
END;
$$;

-- =============================================================================
-- 2. TRANSACTIONAL RPC: CONFIRM_RECEIPT
-- =============================================================================
CREATE OR REPLACE FUNCTION public.confirm_receipt(
    p_receipt_id UUID,
    p_receipt JSONB,
    p_items JSONB
)
RETURNS public.receipts
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_existing_receipt public.receipts%ROWTYPE;
    v_updated_receipt public.receipts%ROWTYPE;
    v_item RECORD;
    v_product_id UUID;
    v_norm RECORD;
    v_sum_lines NUMERIC(12,2) := 0;
    v_subtotal NUMERIC(12,2);
    v_tax NUMERIC(12,2);
    v_discount_total NUMERIC(12,2);
    v_deposit_total NUMERIC(12,2);
    v_total NUMERIC(12,2);
    v_line_check NUMERIC(12,2) := 0;
    v_total_check NUMERIC(12,2) := 0;
    v_has_discrepancy BOOLEAN := FALSE;
    v_discrepancy_amount NUMERIC(12,2) := NULL;
    v_fingerprint TEXT;
    v_item_count INT;
BEGIN
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Not authenticated' USING ERRCODE = '28000';
    END IF;

    -- 1. Verify receipt ownership
    SELECT * INTO v_existing_receipt
    FROM public.receipts
    WHERE id = p_receipt_id AND user_id = v_user_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Receipt not found or permission denied' USING ERRCODE = 'P0002';
    END IF;

    -- Validate items array
    v_item_count := jsonb_array_length(p_items);
    IF v_item_count IS NULL OR v_item_count = 0 THEN
        RAISE EXCEPTION 'Receipt must contain at least one line item' USING ERRCODE = '22023';
    END IF;

    -- Parse header amounts
    v_subtotal       := NULLIF(p_receipt->>'subtotal', '')::NUMERIC(12,2);
    v_tax            := COALESCE(NULLIF(p_receipt->>'tax', '')::NUMERIC(12,2), 0);
    v_discount_total := COALESCE(NULLIF(p_receipt->>'discount_total', '')::NUMERIC(12,2), 0);
    v_deposit_total  := COALESCE(NULLIF(p_receipt->>'deposit_total', '')::NUMERIC(12,2), 0);
    v_total          := COALESCE(NULLIF(p_receipt->>'total', '')::NUMERIC(12,2), 0);

    -- 2. Clear old items for this receipt
    DELETE FROM public.items WHERE receipt_id = p_receipt_id AND user_id = v_user_id;

    -- 3. Process and insert each item
    FOR v_item IN SELECT * FROM jsonb_to_recordset(p_items) AS x(
        product_id UUID,
        original_name TEXT,
        normalized_name TEXT,
        brand TEXT,
        category TEXT,
        quantity NUMERIC(12,4),
        unit TEXT,
        unit_price NUMERIC(12,4),
        discount NUMERIC(12,2),
        line_total NUMERIC(12,2),
        package_size NUMERIC(12,4),
        package_unit TEXT,
        unit_dimension TEXT,
        barcode TEXT,
        confidence_score NUMERIC(4,3),
        low_confidence_fields TEXT[],
        is_tax_deductible BOOLEAN,
        warranty_expiry DATE
    )
    LOOP
        v_sum_lines := v_sum_lines + v_item.line_total;

        -- Resolve product identity
        v_product_id := v_item.product_id;
        IF v_product_id IS NOT NULL THEN
            -- Verify user owns the specified product
            IF NOT EXISTS (SELECT 1 FROM public.products WHERE id = v_product_id AND user_id = v_user_id) THEN
                v_product_id := NULL;
            END IF;
        END IF;

        IF v_product_id IS NULL THEN
            -- Attempt exact match on normalized_name + brand + package_size + package_unit
            SELECT id INTO v_product_id
            FROM public.products
            WHERE user_id = v_user_id
              AND normalized_name = lower(btrim(v_item.normalized_name))
              AND brand IS NOT DISTINCT FROM v_item.brand
              AND package_size IS NOT DISTINCT FROM v_item.package_size
              AND package_unit IS NOT DISTINCT FROM v_item.package_unit
            LIMIT 1;

            IF v_product_id IS NULL THEN
                -- Create product
                INSERT INTO public.products (
                    user_id,
                    normalized_name,
                    display_name,
                    brand,
                    category,
                    package_size,
                    package_unit,
                    unit_dimension,
                    barcode
                ) VALUES (
                    v_user_id,
                    lower(btrim(v_item.normalized_name)),
                    COALESCE(v_item.original_name, v_item.normalized_name),
                    v_item.brand,
                    COALESCE(v_item.category, 'Other'),
                    v_item.package_size,
                    v_item.package_unit,
                    v_item.unit_dimension,
                    v_item.barcode
                )
                RETURNING id INTO v_product_id;
            END IF;
        END IF;

        -- Calculate normalization
        SELECT * INTO v_norm FROM public.calculate_item_normalization(
            v_item.quantity,
            COALESCE(v_item.unit, 'each'),
            v_item.line_total,
            v_item.package_size,
            v_item.package_unit
        );

        -- Insert confirmed item
        INSERT INTO public.items (
            user_id,
            receipt_id,
            product_id,
            original_name,
            normalized_name,
            brand,
            category,
            quantity,
            unit,
            unit_price,
            discount,
            line_total,
            base_unit,
            base_quantity,
            price_per_base_unit,
            confidence_score,
            low_confidence_fields,
            is_tax_deductible,
            warranty_expiry
        ) VALUES (
            v_user_id,
            p_receipt_id,
            v_product_id,
            v_item.original_name,
            lower(btrim(v_item.normalized_name)),
            v_item.brand,
            COALESCE(v_item.category, 'Other'),
            COALESCE(v_item.quantity, 1.0),
            COALESCE(v_item.unit, 'each'),
            v_item.unit_price,
            COALESCE(v_item.discount, 0.0),
            v_item.line_total,
            v_norm.base_unit,
            v_norm.base_quantity,
            v_norm.price_per_base_unit,
            v_item.confidence_score,
            COALESCE(v_item.low_confidence_fields, '{}'),
            COALESCE(v_item.is_tax_deductible, FALSE),
            v_item.warranty_expiry
        );
    END LOOP;

    -- 4. Discrepancy math verification (tolerance 0.05)
    IF v_subtotal IS NOT NULL THEN
        v_line_check := v_sum_lines - v_subtotal;
    END IF;

    v_total_check := (COALESCE(v_subtotal, v_sum_lines) - v_discount_total + v_tax + v_deposit_total) - v_total;

    IF (v_subtotal IS NOT NULL AND ABS(v_line_check) > 0.05) OR (ABS(v_total_check) > 0.05) THEN
        v_has_discrepancy := TRUE;
        v_discrepancy_amount := GREATEST(ABS(v_line_check), ABS(v_total_check));
    ELSE
        v_has_discrepancy := FALSE;
        v_discrepancy_amount := NULL;
    END IF;

    -- 5. Content Fingerprint
    v_fingerprint := encode(
        digest(
            lower(btrim(COALESCE(p_receipt->>'merchant_name', v_existing_receipt.merchant_name))) || '|' ||
            COALESCE(p_receipt->>'purchase_date', v_existing_receipt.purchase_date::text) || '|' ||
            v_total::text || '|' ||
            COALESCE(p_receipt->>'receipt_number', ''),
            'sha256'
        ),
        'hex'
    );

    -- 6. Update receipt header atomically
    UPDATE public.receipts SET
        merchant_name       = COALESCE(p_receipt->>'merchant_name', merchant_name),
        merchant_address    = p_receipt->>'merchant_address',
        store_location      = p_receipt->>'store_location',
        purchase_date       = COALESCE((p_receipt->>'purchase_date')::DATE, purchase_date),
        purchase_time       = (p_receipt->>'purchase_time')::TIME,
        receipt_number      = p_receipt->>'receipt_number',
        subtotal            = v_subtotal,
        tax                 = v_tax,
        discount_total      = v_discount_total,
        deposit_total       = v_deposit_total,
        total               = v_total,
        currency            = COALESCE(p_receipt->>'currency', currency),
        payment_method      = p_receipt->>'payment_method',
        notes               = p_receipt->>'notes',
        has_math_discrepancy = v_has_discrepancy,
        discrepancy_amount  = v_discrepancy_amount,
        content_fingerprint = v_fingerprint,
        review_status       = 'confirmed',
        updated_at          = CURRENT_TIMESTAMP
    WHERE id = p_receipt_id AND user_id = v_user_id
    RETURNING * INTO v_updated_receipt;

    RETURN v_updated_receipt;
END;
$$;

-- =============================================================================
-- 3. ANALYTICAL VIEW: V_PRICE_BOOK_SUMMARY
-- =============================================================================
CREATE OR REPLACE VIEW public.v_price_book_summary
WITH (security_invoker = true)
AS
WITH product_stats AS (
    SELECT 
        p.id AS product_id,
        p.user_id,
        p.display_name,
        p.brand,
        p.category,
        p.package_size,
        p.package_unit,
        p.unit_dimension,
        -- Effective unit price: line_total / quantity
        ROUND(i.line_total / i.quantity, 4) AS effective_unit_price,
        i.price_per_base_unit,
        i.base_unit,
        r.purchase_date,
        r.merchant_name,
        ROW_NUMBER() OVER (PARTITION BY p.id ORDER BY r.purchase_date DESC, r.created_at DESC) AS rn
    FROM public.products p
    JOIN public.items i ON i.product_id = p.id
    JOIN public.receipts r ON r.id = i.receipt_id
    JOIN public.profiles pr ON pr.id = p.user_id
    WHERE r.review_status = 'confirmed'
      AND r.currency = pr.preferred_currency
)
SELECT 
    ps.product_id,
    ps.user_id,
    ps.display_name,
    ps.brand,
    ps.category,
    ps.package_size,
    ps.package_unit,
    ps.unit_dimension,
    MAX(CASE WHEN ps.rn = 1 THEN ps.effective_unit_price END) AS latest_price,
    MIN(ps.effective_unit_price) AS min_price,
    MAX(ps.effective_unit_price) AS max_price,
    ROUND(AVG(ps.effective_unit_price), 4) AS avg_price,
    MAX(CASE WHEN ps.rn = 1 THEN ps.price_per_base_unit END) AS latest_price_per_base_unit,
    MIN(ps.price_per_base_unit) AS min_price_per_base_unit,
    MAX(CASE WHEN ps.rn = 1 THEN ps.base_unit END) AS base_unit,
    COUNT(*)::INT AS purchase_count,
    COUNT(DISTINCT ps.merchant_name)::INT AS retailer_count,
    MAX(ps.purchase_date) AS last_purchased_date
FROM product_stats ps
GROUP BY 
    ps.product_id, ps.user_id, ps.display_name, ps.brand,
    ps.category, ps.package_size, ps.package_unit, ps.unit_dimension;

-- =============================================================================
-- 4. RPC: GET_DASHBOARD_METRICS
-- =============================================================================
CREATE OR REPLACE FUNCTION public.get_dashboard_metrics(
    p_start DATE,
    p_end DATE,
    p_granularity TEXT DEFAULT 'month'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_currency CHAR(3);
    v_total_spend NUMERIC(12,2) := 0;
    v_receipt_count INT := 0;
    v_item_count INT := 0;
    v_avg_receipt NUMERIC(12,2) := 0;
    v_time_buckets JSONB := '[]'::JSONB;
    v_categories JSONB := '[]'::JSONB;
    v_retailers JSONB := '[]'::JSONB;
    v_excluded_count INT := 0;
BEGIN
    SELECT preferred_currency INTO v_currency
    FROM public.profiles WHERE id = v_user_id;

    -- Aggregate totals
    SELECT 
        COALESCE(SUM(r.total), 0),
        COUNT(DISTINCT r.id),
        COALESCE(AVG(r.total), 0)
    INTO v_total_spend, v_receipt_count, v_avg_receipt
    FROM public.receipts r
    WHERE r.user_id = v_user_id
      AND r.review_status = 'confirmed'
      AND r.currency = v_currency
      AND r.purchase_date BETWEEN p_start AND p_end;

    SELECT COUNT(*)
    INTO v_item_count
    FROM public.items i
    JOIN public.receipts r ON r.id = i.receipt_id
    WHERE r.user_id = v_user_id
      AND r.review_status = 'confirmed'
      AND r.currency = v_currency
      AND r.purchase_date BETWEEN p_start AND p_end;

    -- Excluded currencies in range
    SELECT COUNT(*) INTO v_excluded_count
    FROM public.receipts r
    WHERE r.user_id = v_user_id
      AND r.review_status = 'confirmed'
      AND r.currency <> v_currency
      AND r.purchase_date BETWEEN p_start AND p_end;

    -- Time buckets (day | week | month; weeks start Monday)
    WITH buckets AS (
        SELECT 
            CASE p_granularity
                WHEN 'day'   THEN date_trunc('day', r.purchase_date)::DATE
                WHEN 'week'  THEN date_trunc('week', r.purchase_date)::DATE
                ELSE              date_trunc('month', r.purchase_date)::DATE
            END AS bucket_start,
            SUM(r.total) AS amount,
            COUNT(*) AS count
        FROM public.receipts r
        WHERE r.user_id = v_user_id
          AND r.review_status = 'confirmed'
          AND r.currency = v_currency
          AND r.purchase_date BETWEEN p_start AND p_end
        GROUP BY 1
        ORDER BY 1 ASC
    )
    SELECT COALESCE(jsonb_agg(jsonb_build_object(
        'bucket_start', bucket_start,
        'amount', amount,
        'receipt_count', count
    )), '[]'::JSONB) INTO v_time_buckets FROM buckets;

    -- Category breakdown
    WITH cats AS (
        SELECT 
            i.category,
            SUM(i.line_total) AS amount,
            COUNT(i.id) AS item_count,
            CASE WHEN v_total_spend > 0 
                 THEN ROUND((SUM(i.line_total) / v_total_spend) * 100, 2)
                 ELSE 0 
            END AS percentage
        FROM public.items i
        JOIN public.receipts r ON r.id = i.receipt_id
        WHERE r.user_id = v_user_id
          AND r.review_status = 'confirmed'
          AND r.currency = v_currency
          AND r.purchase_date BETWEEN p_start AND p_end
        GROUP BY i.category
        ORDER BY amount DESC
    )
    SELECT COALESCE(jsonb_agg(jsonb_build_object(
        'category', category,
        'amount', amount,
        'percentage', percentage,
        'item_count', item_count
    )), '[]'::JSONB) INTO v_categories FROM cats;

    -- Top 5 retailers
    WITH stores AS (
        SELECT 
            r.merchant_name,
            SUM(r.total) AS amount,
            COUNT(r.id) AS receipt_count
        FROM public.receipts r
        WHERE r.user_id = v_user_id
          AND r.review_status = 'confirmed'
          AND r.currency = v_currency
          AND r.purchase_date BETWEEN p_start AND p_end
        GROUP BY r.merchant_name
        ORDER BY amount DESC
        LIMIT 5
    )
    SELECT COALESCE(jsonb_agg(jsonb_build_object(
        'merchant_name', merchant_name,
        'amount', amount,
        'receipt_count', receipt_count
    )), '[]'::JSONB) INTO v_retailers FROM stores;

    RETURN jsonb_build_object(
        'total_spend', v_total_spend,
        'receipt_count', v_receipt_count,
        'item_count', v_item_count,
        'average_receipt_total', ROUND(v_avg_receipt, 2),
        'currency', v_currency,
        'time_buckets', v_time_buckets,
        'category_breakdown', v_categories,
        'top_retailers', v_retailers,
        'excluded_other_currency_count', v_excluded_count
    );
END;
$$;

-- =============================================================================
-- 5. RPC: SEARCH_PRICE_BOOK
-- =============================================================================
CREATE OR REPLACE FUNCTION public.search_price_book(
    p_query TEXT DEFAULT NULL,
    p_category TEXT DEFAULT NULL,
    p_brand TEXT DEFAULT NULL,
    p_retailer TEXT DEFAULT NULL,
    p_start DATE DEFAULT NULL,
    p_end DATE DEFAULT NULL,
    p_min NUMERIC DEFAULT NULL,
    p_max NUMERIC DEFAULT NULL
)
RETURNS TABLE (
    product_id UUID,
    display_name TEXT,
    brand TEXT,
    category TEXT,
    package_size NUMERIC,
    package_unit TEXT,
    latest_price NUMERIC,
    min_price NUMERIC,
    max_price NUMERIC,
    avg_price NUMERIC,
    latest_price_per_base_unit NUMERIC,
    min_price_per_base_unit NUMERIC,
    base_unit TEXT,
    purchase_count INT,
    retailer_count INT,
    last_purchased_date DATE
)
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
BEGIN
    RETURN QUERY
    SELECT 
        v.product_id,
        v.display_name,
        v.brand,
        v.category,
        v.package_size,
        v.package_unit,
        v.latest_price,
        v.min_price,
        v.max_price,
        v.avg_price,
        v.latest_price_per_base_unit,
        v.min_price_per_base_unit,
        v.base_unit,
        v.purchase_count,
        v.retailer_count,
        v.last_purchased_date
    FROM public.v_price_book_summary v
    WHERE (p_query IS NULL OR v.display_name ILIKE '%' || p_query || '%' OR v.brand ILIKE '%' || p_query || '%')
      AND (p_category IS NULL OR v.category = p_category)
      AND (p_brand IS NULL OR v.brand ILIKE p_brand)
      AND (p_min IS NULL OR v.latest_price >= p_min)
      AND (p_max IS NULL OR v.latest_price <= p_max)
      AND (
          p_retailer IS NULL OR EXISTS (
              SELECT 1 FROM public.items i
              JOIN public.receipts r ON r.id = i.receipt_id
              WHERE i.product_id = v.product_id
                AND r.merchant_normalized = lower(btrim(p_retailer))
                AND r.review_status = 'confirmed'
                AND (p_start IS NULL OR r.purchase_date >= p_start)
                AND (p_end IS NULL OR r.purchase_date <= p_end)
          )
      )
    ORDER BY v.last_purchased_date DESC, v.display_name ASC;
END;
$$;

-- =============================================================================
-- 6. RPC: GET_PRODUCT_STORE_COMPARISON
-- =============================================================================
CREATE OR REPLACE FUNCTION public.get_product_store_comparison(p_product_id UUID)
RETURNS TABLE (
    retailer TEXT,
    latest_price NUMERIC,
    latest_date DATE,
    lowest_price NUMERIC,
    lowest_date DATE,
    price_per_base_unit NUMERIC,
    base_unit TEXT,
    purchase_count INT,
    is_lowest BOOLEAN
)
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
DECLARE
    v_global_min NUMERIC;
BEGIN
    -- Determine global minimum across stores for badge highlight
    SELECT MIN(i.line_total / i.quantity) INTO v_global_min
    FROM public.items i
    JOIN public.receipts r ON r.id = i.receipt_id
    WHERE i.product_id = p_product_id
      AND r.review_status = 'confirmed';

    RETURN QUERY
    WITH store_purchases AS (
        SELECT 
            r.merchant_name,
            ROUND(i.line_total / i.quantity, 4) AS unit_price,
            i.price_per_base_unit,
            i.base_unit,
            r.purchase_date,
            ROW_NUMBER() OVER (PARTITION BY r.merchant_name ORDER BY r.purchase_date DESC, r.created_at DESC) AS rn_latest,
            ROW_NUMBER() OVER (PARTITION BY r.merchant_name ORDER BY (i.line_total / i.quantity) ASC, r.purchase_date DESC) AS rn_lowest
        FROM public.items i
        JOIN public.receipts r ON r.id = i.receipt_id
        WHERE i.product_id = p_product_id
          AND r.review_status = 'confirmed'
    )
    SELECT 
        sp.merchant_name AS retailer,
        MAX(CASE WHEN sp.rn_latest = 1 THEN sp.unit_price END) AS latest_price,
        MAX(CASE WHEN sp.rn_latest = 1 THEN sp.purchase_date END) AS latest_date,
        MIN(sp.unit_price) AS lowest_price,
        MAX(CASE WHEN sp.rn_lowest = 1 THEN sp.purchase_date END) AS lowest_date,
        MAX(CASE WHEN sp.rn_latest = 1 THEN sp.price_per_base_unit END) AS price_per_base_unit,
        MAX(CASE WHEN sp.rn_latest = 1 THEN sp.base_unit END) AS base_unit,
        COUNT(*)::INT AS purchase_count,
        (MIN(sp.unit_price) <= v_global_min) AS is_lowest
    FROM store_purchases sp
    GROUP BY sp.merchant_name
    ORDER BY lowest_price ASC;
END;
$$;

-- =============================================================================
-- 7. RPC: GET_PRODUCT_PRICE_HISTORY
-- =============================================================================
CREATE OR REPLACE FUNCTION public.get_product_price_history(p_product_id UUID)
RETURNS TABLE (
    receipt_id UUID,
    purchase_date DATE,
    retailer TEXT,
    effective_unit_price NUMERIC,
    line_total NUMERIC,
    quantity NUMERIC,
    unit TEXT,
    price_per_base_unit NUMERIC,
    base_unit TEXT
)
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
BEGIN
    RETURN QUERY
    SELECT 
        r.id AS receipt_id,
        r.purchase_date,
        r.merchant_name AS retailer,
        ROUND(i.line_total / i.quantity, 4) AS effective_unit_price,
        i.line_total,
        i.quantity,
        i.unit,
        i.price_per_base_unit,
        i.base_unit
    FROM public.items i
    JOIN public.receipts r ON r.id = i.receipt_id
    WHERE i.product_id = p_product_id
      AND r.review_status = 'confirmed'
    ORDER BY r.purchase_date DESC, r.created_at DESC;
END;
$$;

-- =============================================================================
-- 8. RPC: SEARCH_RECEIPTS
-- =============================================================================
CREATE OR REPLACE FUNCTION public.search_receipts(
    p_query TEXT DEFAULT NULL,
    p_status TEXT DEFAULT NULL,
    p_retailer TEXT DEFAULT NULL,
    p_start DATE DEFAULT NULL,
    p_end DATE DEFAULT NULL,
    p_sort TEXT DEFAULT 'newest'
)
RETURNS TABLE (
    id UUID,
    merchant_name TEXT,
    purchase_date DATE,
    total NUMERIC,
    currency CHAR(3),
    item_count INT,
    review_status TEXT,
    extraction_status TEXT,
    has_math_discrepancy BOOLEAN,
    discrepancy_amount NUMERIC,
    file_paths TEXT[]
)
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
BEGIN
    RETURN QUERY
    SELECT 
        r.id,
        r.merchant_name,
        r.purchase_date,
        r.total,
        r.currency,
        COUNT(i.id)::INT AS item_count,
        r.review_status,
        r.extraction_status,
        r.has_math_discrepancy,
        r.discrepancy_amount,
        r.file_paths
    FROM public.receipts r
    LEFT JOIN public.items i ON i.receipt_id = r.id
    WHERE r.user_id = auth.uid()
      AND (p_status IS NULL OR r.review_status = p_status)
      AND (p_retailer IS NULL OR r.merchant_normalized = lower(btrim(p_retailer)))
      AND (p_start IS NULL OR r.purchase_date >= p_start)
      AND (p_end IS NULL OR r.purchase_date <= p_end)
      AND (
          p_query IS NULL OR 
          r.merchant_name ILIKE '%' || p_query || '%' OR
          EXISTS (
              SELECT 1 FROM public.items it
              WHERE it.receipt_id = r.id
                AND it.normalized_name ILIKE '%' || lower(btrim(p_query)) || '%'
          )
      )
    GROUP BY r.id
    ORDER BY 
        CASE WHEN p_sort = 'newest'  THEN r.purchase_date END DESC,
        CASE WHEN p_sort = 'oldest'  THEN r.purchase_date END ASC,
        CASE WHEN p_sort = 'highest' THEN r.total END DESC,
        CASE WHEN p_sort = 'lowest'  THEN r.total END ASC,
        r.created_at DESC;
END;
$$;

-- =============================================================================
-- 9. RPC: GET_PRICE_MOVERS
-- =============================================================================
CREATE OR REPLACE FUNCTION public.get_price_movers(
    p_start DATE,
    p_end DATE,
    p_min_purchases INT DEFAULT 3
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_currency CHAR(3);
    v_result JSONB;
BEGIN
    SELECT preferred_currency INTO v_currency
    FROM public.profiles WHERE id = v_user_id;

    WITH qualified_purchases AS (
        SELECT 
            p.id AS product_id,
            p.display_name,
            p.brand,
            p.category,
            COALESCE(i.price_per_base_unit, ROUND(i.line_total / i.quantity, 4)) AS comp_price,
            r.purchase_date,
            r.merchant_name,
            ROW_NUMBER() OVER (PARTITION BY p.id ORDER BY r.purchase_date ASC) AS asc_seq,
            ROW_NUMBER() OVER (PARTITION BY p.id ORDER BY r.purchase_date DESC) AS desc_seq,
            COUNT(*) OVER (PARTITION BY p.id) AS total_purchases,
            COUNT(DISTINCT r.merchant_name) OVER (PARTITION BY p.id) AS store_count
        FROM public.products p
        JOIN public.items i ON i.product_id = p.id
        JOIN public.receipts r ON r.id = i.receipt_id
        WHERE p.user_id = v_user_id
          AND r.review_status = 'confirmed'
          AND r.currency = v_currency
          AND r.purchase_date BETWEEN p_start AND p_end
    ),
    product_changes AS (
        SELECT 
            product_id,
            display_name,
            brand,
            category,
            total_purchases,
            store_count,
            AVG(CASE WHEN asc_seq <= 2 THEN comp_price END) AS start_avg_price,
            AVG(CASE WHEN desc_seq <= 2 THEN comp_price END) AS end_avg_price
        FROM qualified_purchases
        WHERE total_purchases >= p_min_purchases
        GROUP BY product_id, display_name, brand, category, total_purchases, store_count
    ),
    computed_movers AS (
        SELECT 
            pc.*,
            CASE WHEN start_avg_price > 0 
                 THEN ROUND(((end_avg_price - start_avg_price) / start_avg_price) * 100, 2)
                 ELSE 0 
            END AS change_percent
        FROM product_changes pc
    )
    SELECT jsonb_build_object(
        'rising', COALESCE((
            SELECT jsonb_agg(to_jsonb(m)) 
            FROM (SELECT * FROM computed_movers WHERE change_percent > 0 ORDER BY change_percent DESC LIMIT 5) m
        ), '[]'::JSONB),
        'falling', COALESCE((
            SELECT jsonb_agg(to_jsonb(m)) 
            FROM (SELECT * FROM computed_movers WHERE change_percent < 0 ORDER BY change_percent ASC LIMIT 5) m
        ), '[]'::JSONB),
        'most_purchased', COALESCE((
            SELECT jsonb_agg(to_jsonb(m)) 
            FROM (SELECT * FROM computed_movers ORDER BY total_purchases DESC LIMIT 5) m
        ), '[]'::JSONB),
        'multi_store', COALESCE((
            SELECT jsonb_agg(to_jsonb(m)) 
            FROM (SELECT * FROM computed_movers WHERE store_count > 1 ORDER BY store_count DESC LIMIT 5) m
        ), '[]'::JSONB)
    ) INTO v_result;

    RETURN v_result;
END;
$$;

-- =============================================================================
-- 10. RPC: MERGE_PRODUCTS
-- =============================================================================
CREATE OR REPLACE FUNCTION public.merge_products(
    p_keep_id UUID,
    p_remove_id UUID
)
RETURNS void
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
DECLARE
    v_user_id UUID := auth.uid();
BEGIN
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Not authenticated' USING ERRCODE = '28000';
    END IF;

    IF p_keep_id = p_remove_id THEN
        RAISE EXCEPTION 'Cannot merge product into itself' USING ERRCODE = '22023';
    END IF;

    -- Verify ownership of both products
    IF NOT EXISTS (SELECT 1 FROM public.products WHERE id = p_keep_id AND user_id = v_user_id) OR
       NOT EXISTS (SELECT 1 FROM public.products WHERE id = p_remove_id AND user_id = v_user_id) THEN
        RAISE EXCEPTION 'Products not found or permission denied' USING ERRCODE = 'P0002';
    END IF;

    -- Reassign all items from p_remove_id to p_keep_id
    UPDATE public.items
    SET product_id = p_keep_id,
        updated_at = CURRENT_TIMESTAMP
    WHERE product_id = p_remove_id AND user_id = v_user_id;

    -- Remove merged product
    DELETE FROM public.products
    WHERE id = p_remove_id AND user_id = v_user_id;
END;
$$;
