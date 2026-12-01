-- =============================================================================
-- CARTLEDGER — MIGRATION 004: SEED DEMO DATA
-- =============================================================================
-- Description: Realistic sandbox seed data for ONE demo user to validate
--              the dashboard, analytics, Price Book cross-store comparison,
--              discrepancy banners, and currency filtering.
-- Note: Replace '00000000-0000-0000-0000-000000000001' with your target auth.users id.
-- =============================================================================

DO $$
DECLARE
    v_demo_user_id UUID := '00000000-0000-0000-0000-000000000001';
    v_rec_tj UUID := gen_random_uuid();
    v_rec_wf UUID := gen_random_uuid();
    v_rec_tgt UUID := gen_random_uuid();
    v_rec_pending UUID := gen_random_uuid();
    v_rec_eur UUID := gen_random_uuid();
    
    v_prod_milk UUID := gen_random_uuid();
    v_prod_eggs UUID := gen_random_uuid();
    v_prod_apples UUID := gen_random_uuid();
    v_prod_coffee UUID := gen_random_uuid();
    v_prod_paper UUID := gen_random_uuid();
BEGIN
    -- Ensure test user exists in auth.users or profiles
    INSERT INTO public.profiles (
        id, email, full_name, preferred_currency, timezone, onboarding_completed, notifications_enabled
    ) VALUES (
        v_demo_user_id,
        'demo@cartledger.app',
        'Alex Mercer',
        'USD',
        'America/New_York',
        TRUE,
        TRUE
    ) ON CONFLICT (id) DO UPDATE SET
        preferred_currency = 'USD',
        timezone = 'America/New_York',
        onboarding_completed = TRUE;

    -- =========================================================================
    -- 1. PRODUCTS
    -- =========================================================================
    INSERT INTO public.products (id, user_id, normalized_name, display_name, brand, category, package_size, package_unit, unit_dimension)
    VALUES
        (v_prod_milk, v_demo_user_id, 'whole milk 1 gal', 'Organic Whole Milk 1 Gallon', 'Horizon Organic', 'Dairy', 1, 'gal', 'volume'),
        (v_prod_eggs, v_demo_user_id, 'large brown eggs 12ct', 'Pasture-Raised Large Brown Eggs (12 count)', 'Vital Farms', 'Dairy', 12, 'each', 'count'),
        (v_prod_apples, v_demo_user_id, 'honeycrisp apples', 'Honeycrisp Apples (Bulk)', NULL, 'Produce', NULL, 'lb', 'mass'),
        (v_prod_coffee, v_demo_user_id, 'medium roast coffee beans 12oz', 'Major Dickason''s Blend Whole Bean Coffee 12oz', 'Peet''s Coffee', 'Pantry', 12, 'oz', 'mass'),
        (v_prod_paper, v_demo_user_id, 'paper towels 6 rolls', 'Select-A-Size Paper Towels (6 Double Rolls)', 'Bounty', 'Household', 6, 'each', 'count')
    ON CONFLICT DO NOTHING;

    -- =========================================================================
    -- 2. CONFIRMED RECEIPTS & ITEMS
    -- =========================================================================

    -- Receipt 1: Trader Joe's (Nov 12, 2026)
    INSERT INTO public.receipts (
        id, user_id, merchant_name, store_location, purchase_date, purchase_time,
        receipt_number, subtotal, tax, discount_total, deposit_total, total,
        currency, payment_method, source, review_status, extraction_status
    ) VALUES (
        v_rec_tj, v_demo_user_id, 'Trader Joe''s', 'Store #542 - Brooklyn, NY',
        '2026-11-12', '14:22:00', 'TJ-98214', 18.27, 0.00, 0.00, 0.00, 18.27,
        'USD', 'Apple Pay (Visa *4821)', 'camera', 'confirmed', 'extracted'
    );

    INSERT INTO public.items (
        user_id, receipt_id, product_id, original_name, normalized_name, brand, category,
        quantity, unit, unit_price, discount, line_total, base_unit, base_quantity, price_per_base_unit, confidence_score
    ) VALUES
        (v_demo_user_id, v_rec_tj, v_prod_milk, 'Organic Whole Milk 1 Gal', 'whole milk 1 gal', 'Horizon Organic', 'Dairy', 1.0, 'each', 5.99, 0.00, 5.99, '100ml', 3785.4118, 0.1582, 0.98),
        (v_demo_user_id, v_rec_tj, v_prod_eggs, 'Pasture Raised Eggs 12pk', 'large brown eggs 12ct', 'Vital Farms', 'Dairy', 1.0, 'each', 6.49, 0.00, 6.49, 'each', 12.0, 0.5408, 0.99),
        (v_demo_user_id, v_rec_tj, v_prod_apples, 'Honeycrisp Apples', 'honeycrisp apples', NULL, 'Produce', 2.10, 'lb', 2.76, 0.00, 5.79, '100g', 952.5440, 0.6078, 0.95);

    -- Receipt 2: Whole Foods Market (Nov 20, 2026)
    INSERT INTO public.receipts (
        id, user_id, merchant_name, store_location, purchase_date, purchase_time,
        receipt_number, subtotal, tax, discount_total, deposit_total, total,
        currency, payment_method, source, review_status, extraction_status
    ) VALUES (
        v_rec_wf, v_demo_user_id, 'Whole Foods Market', 'Columbus Circle - New York, NY',
        '2026-11-20', '18:45:00', 'WF-44120', 28.27, 0.00, 2.00, 0.00, 26.27,
        'USD', 'Mastercard *1102', 'gallery', 'confirmed', 'extracted'
    );

    INSERT INTO public.items (
        user_id, receipt_id, product_id, original_name, normalized_name, brand, category,
        quantity, unit, unit_price, discount, line_total, base_unit, base_quantity, price_per_base_unit, confidence_score
    ) VALUES
        (v_demo_user_id, v_rec_wf, v_prod_milk, 'Horizon Organic Whole Milk Gal', 'whole milk 1 gal', 'Horizon Organic', 'Dairy', 1.0, 'each', 6.49, 0.00, 6.49, '100ml', 3785.4118, 0.1714, 0.99),
        (v_demo_user_id, v_rec_wf, v_prod_eggs, 'Vital Farms Pasture Eggs 12ct', 'large brown eggs 12ct', 'Vital Farms', 'Dairy', 1.0, 'each', 6.99, 1.00, 5.99, 'each', 12.0, 0.4992, 0.97),
        (v_demo_user_id, v_rec_wf, v_prod_coffee, 'Peets Coffee Major Dickasons 12oz', 'medium roast coffee beans 12oz', 'Peet''s Coffee', 'Pantry', 1.0, 'each', 14.79, 1.00, 13.79, '100g', 340.1943, 4.0536, 0.96);

    -- Receipt 3: Target (Nov 25, 2026)
    INSERT INTO public.receipts (
        id, user_id, merchant_name, store_location, purchase_date, purchase_time,
        receipt_number, subtotal, tax, discount_total, deposit_total, total,
        currency, payment_method, source, review_status, extraction_status
    ) VALUES (
        v_rec_tgt, v_demo_user_id, 'Target', 'Atlantic Terminal - Brooklyn, NY',
        '2026-11-25', '11:10:00', 'TGT-88129', 22.98, 2.04, 0.00, 0.00, 25.02,
        'USD', 'Visa Debit *9021', 'pdf', 'confirmed', 'extracted'
    );

    INSERT INTO public.items (
        user_id, receipt_id, product_id, original_name, normalized_name, brand, category,
        quantity, unit, unit_price, discount, line_total, base_unit, base_quantity, price_per_base_unit, confidence_score
    ) VALUES
        (v_demo_user_id, v_rec_tgt, v_prod_paper, 'Bounty Select-a-Size 6pk', 'paper towels 6 rolls', 'Bounty', 'Household', 1.0, 'each', 16.99, 0.00, 16.99, 'each', 6.0, 2.8317, 0.99),
        (v_demo_user_id, v_rec_tgt, v_prod_milk, 'Horizon Organic Milk Gallon', 'whole milk 1 gal', 'Horizon Organic', 'Dairy', 1.0, 'each', 5.99, 0.00, 5.99, '100ml', 3785.4118, 0.1582, 0.98);

    -- =========================================================================
    -- 3. UNCONFIRMED RECEIPT (In Review Queue - MUST NOT COUNT IN ANALYTICS)
    -- =========================================================================
    INSERT INTO public.receipts (
        id, user_id, merchant_name, store_location, purchase_date, purchase_time,
        receipt_number, subtotal, tax, discount_total, deposit_total, total,
        currency, payment_method, source, review_status, extraction_status,
        has_math_discrepancy, discrepancy_amount
    ) VALUES (
        v_rec_pending, v_demo_user_id, 'Costco Wholesale', 'Sunset Park - Brooklyn, NY',
        '2026-11-29', '16:05:00', 'CST-0012', 45.00, 4.00, 0.00, 0.00, 51.00,
        'USD', 'Visa *4821', 'camera', 'needs_review', 'extracted',
        TRUE, 2.00
    );

    -- =========================================================================
    -- 4. FOREIGN CURRENCY RECEIPT (EUR - MUST BE EXCLUDED FROM USD TOTALS)
    -- =========================================================================
    INSERT INTO public.receipts (
        id, user_id, merchant_name, store_location, purchase_date, purchase_time,
        receipt_number, subtotal, tax, discount_total, deposit_total, total,
        currency, payment_method, source, review_status, extraction_status
    ) VALUES (
        v_rec_eur, v_demo_user_id, 'Monoprix', 'Paris, France',
        '2026-11-05', '12:30:00', 'MPX-9128', 14.50, 0.00, 0.00, 0.00, 14.50,
        'EUR', 'Credit Card', 'gallery', 'confirmed', 'extracted'
    );

    RAISE NOTICE 'Demo seed data successfully inserted for user: %', v_demo_user_id;
END;
$$;
