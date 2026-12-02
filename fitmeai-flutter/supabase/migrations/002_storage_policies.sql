-- FitMeAI Private Storage Bucket & Strict User-Scoped RLS Policies
-- Only the authenticated owner (and service_role backend functions) can access their body photos.

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'body-photos',
  'body-photos',
  FALSE,
  10485760, -- 10 MB max per photo
  ARRAY['image/jpeg', 'image/png', 'image/webp']
)
ON CONFLICT (id) DO UPDATE SET
  public = FALSE,
  file_size_limit = 10485760,
  allowed_mime_types = ARRAY['image/jpeg', 'image/png', 'image/webp'];

-- Ensure users can only read, upload, update, and delete objects under <user_id>/...
CREATE POLICY "Users can view own body photos in storage"
  ON storage.objects FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'body-photos'
    AND auth.uid()::text = (storage.foldername(name))[1]
  );

CREATE POLICY "Users can upload own body photos in storage"
  ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'body-photos'
    AND auth.uid()::text = (storage.foldername(name))[1]
  );

CREATE POLICY "Users can update own body photos in storage"
  ON storage.objects FOR UPDATE
  TO authenticated
  USING (
    bucket_id = 'body-photos'
    AND auth.uid()::text = (storage.foldername(name))[1]
  )
  WITH CHECK (
    bucket_id = 'body-photos'
    AND auth.uid()::text = (storage.foldername(name))[1]
  );

CREATE POLICY "Users can delete own body photos in storage"
  ON storage.objects FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'body-photos'
    AND auth.uid()::text = (storage.foldername(name))[1]
  );
