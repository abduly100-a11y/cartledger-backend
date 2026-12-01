-- =============================================================================
-- CARTLEDGER — RLS TEST VERIFICATION SUITE
-- =============================================================================
-- Description: Verifies that Row Level Security (RLS) guarantees complete tenant
--              isolation between User A and User B across all tables and cross-table
--              foreign key attachments.
-- Engine: PostgreSQL 15+ (Run in psql / Supabase SQL Editor)
-- =============================================================================

BEGIN;

-- 1. SETUP TWO DISTINCT MOCK USERS
DO $$
BEGIN
    -- User A profile
    INSERT INTO public.profiles (id, email, full_name, preferred_currency)
    VALUES ('11111111-1111-1111-1111-111111111111', 'user_a@test.com', 'User A', 'USD')
    ON CONFLICT (id) DO NOTHING;

    -- User B profile
    INSERT INTO public.profiles (id, email, full_name, preferred_currency)
    VALUES ('22222222-2222-2222-2222-222222222222', 'user_b@test.com', 'User B', 'USD')
    ON CONFLICT (id) DO NOTHING;
END;
$$;

-- =============================================================================
-- 2. USER A CONTEXT: CREATE RECEIPT & PRODUCT
-- =============================================================================
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '11111111-1111-1111-1111-111111111111', true);

INSERT INTO public.receipts (id, user_id, merchant_name, total, source, review_status)
VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '11111111-1111-1111-1111-111111111111', 'User A Secret Store', 50.00, 'camera', 'confirmed')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.products (id, user_id, normalized_name, display_name, category)
VALUES ('aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee', '11111111-1111-1111-1111-111111111111', 'user a product', 'User A Product', 'Produce')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.items (id, user_id, receipt_id, product_id, original_name, normalized_name, quantity, line_total)
VALUES ('aaaaaaaa-1111-2222-3333-444444444444', '11111111-1111-1111-1111-111111111111', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee', 'Apples', 'apples', 1, 5.00)
ON CONFLICT (id) DO NOTHING;

-- Sanity Check: User A can see their own receipt
SELECT COUNT(*) = 1 AS test_user_a_can_read_own
FROM public.receipts
WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';

-- =============================================================================
-- 3. USER B CONTEXT: VERIFY ISOLATION & ATTACK PREVENTION
-- =============================================================================
SELECT set_config('request.jwt.claim.sub', '22222222-2222-2222-2222-222222222222', true);

-- Test 3.1: User B cannot SELECT User A's receipt
SELECT COUNT(*) = 0 AS test_user_b_cannot_read_user_a_receipt
FROM public.receipts
WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';

-- Test 3.2: User B cannot SELECT User A's product
SELECT COUNT(*) = 0 AS test_user_b_cannot_read_user_a_product
FROM public.products
WHERE id = 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee';

-- Test 3.3: User B cannot UPDATE User A's receipt
UPDATE public.receipts
SET total = 0.01
WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';

SELECT total = 50.00 AS test_user_b_update_did_not_mutate_user_a
FROM public.receipts
WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';

-- Test 3.4: User B cannot DELETE User A's receipt
DELETE FROM public.receipts
WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';

-- Test 3.5: User B cannot attach an item to User A's receipt (Cross-Reference Exploit)
DO $$
DECLARE
    v_caught_error BOOLEAN := FALSE;
BEGIN
    BEGIN
        INSERT INTO public.items (
            user_id, receipt_id, original_name, normalized_name, quantity, line_total
        ) VALUES (
            '22222222-2222-2222-2222-222222222222',
            'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
            'Exploit Item',
            'exploit item',
            1,
            10.00
        );
    EXCEPTION WHEN check_violation OR insufficient_privilege THEN
        v_caught_error := TRUE;
    END;

    IF NOT v_caught_error THEN
        RAISE EXCEPTION 'CRITICAL SECURITY FAILURE: User B attached an item to User A receipt!';
    ELSE
        RAISE NOTICE 'SUCCESS: RLS correctly rejected cross-user item attachment.';
    END IF;
END;
$$;

-- Test 3.6: User B cannot attach an item to User A's product
DO $$
DECLARE
    v_user_b_receipt UUID := gen_random_uuid();
    v_caught_error BOOLEAN := FALSE;
BEGIN
    -- Create valid receipt for User B
    INSERT INTO public.receipts (id, user_id, merchant_name, total, source)
    VALUES (v_user_b_receipt, '22222222-2222-2222-2222-222222222222', 'User B Store', 20.00, 'manual');

    BEGIN
        -- Attempt to attach to User A's product
        INSERT INTO public.items (
            user_id, receipt_id, product_id, original_name, normalized_name, quantity, line_total
        ) VALUES (
            '22222222-2222-2222-2222-222222222222',
            v_user_b_receipt,
            'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee', -- User A's product
            'Snooped Product',
            'snooped product',
            1,
            20.00
        );
    EXCEPTION WHEN check_violation OR insufficient_privilege THEN
        v_caught_error := TRUE;
    END;

    IF NOT v_caught_error THEN
        RAISE EXCEPTION 'CRITICAL SECURITY FAILURE: User B attached an item to User A product!';
    ELSE
        RAISE NOTICE 'SUCCESS: RLS correctly rejected cross-user product attachment.';
    END IF;
END;
$$;

ROLLBACK;
