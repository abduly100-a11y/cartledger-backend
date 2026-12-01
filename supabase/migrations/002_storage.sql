-- =============================================================================
-- CARTLEDGER — MIGRATION 002: STORAGE BUCKETS & POLICIES
-- =============================================================================
-- Description: Private storage buckets for multi-page receipts and exports,
--              with strict per-user folder-isolated RLS policies.
-- Engine: PostgreSQL 15+ (Supabase Storage)
-- =============================================================================

-- 1. CREATE PRIVATE BUCKETS
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES 
    (
        'receipts',
        'receipts',
        FALSE,
        15728640, -- 15 MB
        ARRAY[
            'image/jpeg',
            'image/png',
            'image/webp',
            'image/heic',
            'application/pdf'
        ]::text[]
    ),
    (
        'exports',
        'exports',
        FALSE,
        10485760, -- 10 MB
        ARRAY[
            'text/csv',
            'application/json'
        ]::text[]
    )
ON CONFLICT (id) DO UPDATE SET
    public = EXCLUDED.public,
    file_size_limit = EXCLUDED.file_size_limit,
    allowed_mime_types = EXCLUDED.allowed_mime_types;

-- =============================================================================
-- 2. STORAGE ROW LEVEL SECURITY POLICIES
-- Path pattern: {user_id}/{receipt_id}/{page_index}.{ext}
--               {user_id}/{export_id}.{ext}
-- Rule: (storage.foldername(name))[1] = auth.uid()::text
-- =============================================================================

-- 2.1 RECEIPTS BUCKET POLICIES
DROP POLICY IF EXISTS "receipts_select_own" ON storage.objects;
CREATE POLICY "receipts_select_own" ON storage.objects
    FOR SELECT TO authenticated
    USING (
        bucket_id = 'receipts' AND
        (storage.foldername(name))[1] = auth.uid()::text
    );

DROP POLICY IF EXISTS "receipts_insert_own" ON storage.objects;
CREATE POLICY "receipts_insert_own" ON storage.objects
    FOR INSERT TO authenticated
    WITH CHECK (
        bucket_id = 'receipts' AND
        (storage.foldername(name))[1] = auth.uid()::text
    );

DROP POLICY IF EXISTS "receipts_update_own" ON storage.objects;
CREATE POLICY "receipts_update_own" ON storage.objects
    FOR UPDATE TO authenticated
    USING (
        bucket_id = 'receipts' AND
        (storage.foldername(name))[1] = auth.uid()::text
    )
    WITH CHECK (
        bucket_id = 'receipts' AND
        (storage.foldername(name))[1] = auth.uid()::text
    );

DROP POLICY IF EXISTS "receipts_delete_own" ON storage.objects;
CREATE POLICY "receipts_delete_own" ON storage.objects
    FOR DELETE TO authenticated
    USING (
        bucket_id = 'receipts' AND
        (storage.foldername(name))[1] = auth.uid()::text
    );

-- 2.2 EXPORTS BUCKET POLICIES
DROP POLICY IF EXISTS "exports_select_own" ON storage.objects;
CREATE POLICY "exports_select_own" ON storage.objects
    FOR SELECT TO authenticated
    USING (
        bucket_id = 'exports' AND
        (storage.foldername(name))[1] = auth.uid()::text
    );

DROP POLICY IF EXISTS "exports_insert_own" ON storage.objects;
CREATE POLICY "exports_insert_own" ON storage.objects
    FOR INSERT TO authenticated
    WITH CHECK (
        bucket_id = 'exports' AND
        (storage.foldername(name))[1] = auth.uid()::text
    );

DROP POLICY IF EXISTS "exports_delete_own" ON storage.objects;
CREATE POLICY "exports_delete_own" ON storage.objects
    FOR DELETE TO authenticated
    USING (
        bucket_id = 'exports' AND
        (storage.foldername(name))[1] = auth.uid()::text
    );

-- =============================================================================
-- 3. SCHEDULED CLEANUP FOR OLD EXPORT FILES (Older than 24h)
-- =============================================================================
CREATE OR REPLACE FUNCTION public.cleanup_expired_exports()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    DELETE FROM storage.objects
    WHERE bucket_id = 'exports'
      AND created_at < (CURRENT_TIMESTAMP - INTERVAL '24 hours');
END;
$$;
