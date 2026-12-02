-- FitMeAI Initial Database Schema
-- Covers: profiles, body_measurements, body_photos, products,
-- product_size_charts, fit_recommendations, analysis_history
-- All tables enforce strict Row Level Security (RLS).

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- Helper trigger for updated_at timestamps
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;

-- ============================================================================
-- 1. PROFILES
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  email TEXT,
  full_name TEXT,
  preferred_unit_system TEXT NOT NULL DEFAULT 'us' CHECK (preferred_unit_system IN ('us', 'metric')),
  height_cm NUMERIC(5, 2) CHECK (height_cm IS NULL OR (height_cm >= 100 AND height_cm <= 230)),
  weight_kg NUMERIC(5, 2) CHECK (weight_kg IS NULL OR (weight_kg >= 30 AND weight_kg <= 250)),
  photo_consent_granted BOOLEAN NOT NULL DEFAULT FALSE,
  photo_consent_granted_at TIMESTAMPTZ,
  onboarding_completed BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER set_profiles_updated_at
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view own profile"
  ON public.profiles FOR SELECT
  USING (auth.uid() = id);

CREATE POLICY "Users can insert own profile"
  ON public.profiles FOR INSERT
  WITH CHECK (auth.uid() = id);

CREATE POLICY "Users can update own profile"
  ON public.profiles FOR UPDATE
  USING (auth.uid() = id)
  WITH CHECK (auth.uid() = id);

CREATE POLICY "Users can delete own profile"
  ON public.profiles FOR DELETE
  USING (auth.uid() = id);

-- Auto-create profile when a new user registers
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (id, email, full_name)
  VALUES (
    NEW.id,
    NEW.email,
    COALESCE(NEW.raw_user_meta_data->>'full_name', '')
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- ============================================================================
-- 2. BODY PHOTOS
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.body_photos (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  photo_type TEXT NOT NULL CHECK (photo_type IN ('front', 'side')),
  storage_path TEXT NOT NULL,
  mime_type TEXT NOT NULL CHECK (mime_type IN ('image/jpeg', 'image/png', 'image/webp')),
  file_size_bytes INTEGER NOT NULL CHECK (file_size_bytes > 0 AND file_size_bytes <= 10485760),
  image_width INTEGER CHECK (image_width IS NULL OR image_width >= 200),
  image_height INTEGER CHECK (image_height IS NULL OR image_height >= 200),
  consent_granted_at TIMESTAMPTZ NOT NULL,
  validation_status TEXT NOT NULL DEFAULT 'validated' CHECK (validation_status IN ('validated', 'flagged', 'deleted')),
  quality_notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (user_id, photo_type)
);

CREATE INDEX IF NOT EXISTS idx_body_photos_user_id ON public.body_photos(user_id);

CREATE TRIGGER set_body_photos_updated_at
  BEFORE UPDATE ON public.body_photos
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.body_photos ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view own body photos"
  ON public.body_photos FOR SELECT
  USING (auth.uid() = user_id);

CREATE POLICY "Users can insert own body photos"
  ON public.body_photos FOR INSERT
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can update own body photos"
  ON public.body_photos FOR UPDATE
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can delete own body photos"
  ON public.body_photos FOR DELETE
  USING (auth.uid() = user_id);

-- ============================================================================
-- 3. BODY MEASUREMENTS
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.body_measurements (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  bust_cm NUMERIC(5, 2) CHECK (bust_cm IS NULL OR (bust_cm >= 50 AND bust_cm <= 180)),
  waist_cm NUMERIC(5, 2) CHECK (waist_cm IS NULL OR (waist_cm >= 40 AND waist_cm <= 170)),
  hips_cm NUMERIC(5, 2) CHECK (hips_cm IS NULL OR (hips_cm >= 55 AND hips_cm <= 190)),
  shoulder_width_cm NUMERIC(5, 2) CHECK (shoulder_width_cm IS NULL OR (shoulder_width_cm >= 25 AND shoulder_width_cm <= 70)),
  inseam_cm NUMERIC(5, 2) CHECK (inseam_cm IS NULL OR (inseam_cm >= 45 AND inseam_cm <= 110)),
  height_cm NUMERIC(5, 2) CHECK (height_cm IS NULL OR (height_cm >= 100 AND height_cm <= 230)),
  weight_kg NUMERIC(5, 2) CHECK (weight_kg IS NULL OR (weight_kg >= 30 AND weight_kg <= 250)),
  measurement_source TEXT NOT NULL DEFAULT 'manual' CHECK (measurement_source IN ('manual', 'cv_model', 'hybrid')),
  model_provider TEXT,
  uncertainty_notes JSONB DEFAULT '{}'::JSONB,
  is_verified_by_user BOOLEAN NOT NULL DEFAULT FALSE,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_body_measurements_user_active
  ON public.body_measurements(user_id, is_active, created_at DESC);

CREATE TRIGGER set_body_measurements_updated_at
  BEFORE UPDATE ON public.body_measurements
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.body_measurements ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view own body measurements"
  ON public.body_measurements FOR SELECT
  USING (auth.uid() = user_id);

CREATE POLICY "Users can insert own body measurements"
  ON public.body_measurements FOR INSERT
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can update own body measurements"
  ON public.body_measurements FOR UPDATE
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can delete own body measurements"
  ON public.body_measurements FOR DELETE
  USING (auth.uid() = user_id);

-- ============================================================================
-- 4. PRODUCTS
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.products (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  source_url TEXT NOT NULL,
  canonical_url TEXT,
  brand TEXT,
  product_name TEXT NOT NULL,
  category TEXT NOT NULL CHECK (category IN ('dress', 'top')),
  image_url TEXT,
  fabric_composition JSONB NOT NULL DEFAULT '[]'::JSONB,
  fabric_stretch TEXT NOT NULL DEFAULT 'unknown' CHECK (fabric_stretch IN ('none', 'low', 'medium', 'high', 'unknown')),
  cut_fit TEXT NOT NULL DEFAULT 'unknown' CHECK (cut_fit IN ('slim', 'tailored', 'regular', 'relaxed', 'oversized', 'unknown')),
  available_sizes TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
  extraction_status TEXT NOT NULL DEFAULT 'manual' CHECK (extraction_status IN ('complete', 'partial', 'blocked', 'manual')),
  extraction_notes TEXT,
  robots_allowed BOOLEAN,
  raw_metadata JSONB DEFAULT '{}'::JSONB,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_products_user_created
  ON public.products(user_id, created_at DESC);

CREATE TRIGGER set_products_updated_at
  BEFORE UPDATE ON public.products
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view own analyzed products"
  ON public.products FOR SELECT
  USING (auth.uid() = user_id);

CREATE POLICY "Users can insert own analyzed products"
  ON public.products FOR INSERT
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can update own analyzed products"
  ON public.products FOR UPDATE
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can delete own analyzed products"
  ON public.products FOR DELETE
  USING (auth.uid() = user_id);

-- ============================================================================
-- 5. PRODUCT SIZE CHARTS
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.product_size_charts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id UUID NOT NULL REFERENCES public.products(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  size_label TEXT NOT NULL,
  size_order INTEGER NOT NULL DEFAULT 0,
  measurement_basis TEXT NOT NULL DEFAULT 'body_chart' CHECK (measurement_basis IN ('body_chart', 'garment_flat', 'unknown')),
  bust_min_cm NUMERIC(5, 2),
  bust_max_cm NUMERIC(5, 2),
  waist_min_cm NUMERIC(5, 2),
  waist_max_cm NUMERIC(5, 2),
  hips_min_cm NUMERIC(5, 2),
  hips_max_cm NUMERIC(5, 2),
  shoulder_cm NUMERIC(5, 2),
  garment_length_cm NUMERIC(5, 2),
  raw_measurements JSONB DEFAULT '{}'::JSONB,
  source TEXT NOT NULL DEFAULT 'extracted' CHECK (source IN ('extracted', 'manual')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_size_charts_product_id
  ON public.product_size_charts(product_id, size_order);

ALTER TABLE public.product_size_charts ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view own product size charts"
  ON public.product_size_charts FOR SELECT
  USING (auth.uid() = user_id);

CREATE POLICY "Users can insert own product size charts"
  ON public.product_size_charts FOR INSERT
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can update own product size charts"
  ON public.product_size_charts FOR UPDATE
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can delete own product size charts"
  ON public.product_size_charts FOR DELETE
  USING (auth.uid() = user_id);

-- ============================================================================
-- 6. FIT RECOMMENDATIONS
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.fit_recommendations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  product_id UUID NOT NULL REFERENCES public.products(id) ON DELETE CASCADE,
  measurement_id UUID REFERENCES public.body_measurements(id) ON DELETE SET NULL,
  recommended_size TEXT,
  alternative_size TEXT,
  fit_feel TEXT NOT NULL DEFAULT 'unknown' CHECK (fit_feel IN ('tight', 'regular', 'relaxed', 'unknown')),
  compatibility_score NUMERIC(5, 2) CHECK (compatibility_score IS NULL OR (compatibility_score >= 0 AND compatibility_score <= 100)),
  confidence_level TEXT NOT NULL CHECK (confidence_level IN ('high', 'medium', 'low', 'insufficient')),
  reasoning TEXT NOT NULL,
  size_evaluations JSONB NOT NULL DEFAULT '[]'::JSONB,
  measurement_comparison JSONB NOT NULL DEFAULT '[]'::JSONB,
  missing_information TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
  disclaimer TEXT NOT NULL DEFAULT 'Fit recommendations are data-driven estimates based on available measurements and product details. A perfect fit is not guaranteed.',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_fit_recommendations_user_created
  ON public.fit_recommendations(user_id, created_at DESC);

ALTER TABLE public.fit_recommendations ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view own fit recommendations"
  ON public.fit_recommendations FOR SELECT
  USING (auth.uid() = user_id);

CREATE POLICY "Users can insert own fit recommendations"
  ON public.fit_recommendations FOR INSERT
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can delete own fit recommendations"
  ON public.fit_recommendations FOR DELETE
  USING (auth.uid() = user_id);

-- ============================================================================
-- 7. ANALYSIS HISTORY
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.analysis_history (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  product_id UUID REFERENCES public.products(id) ON DELETE CASCADE,
  recommendation_id UUID REFERENCES public.fit_recommendations(id) ON DELETE CASCADE,
  source_url TEXT NOT NULL,
  brand TEXT,
  product_name TEXT,
  category TEXT CHECK (category IS NULL OR category IN ('dress', 'top')),
  recommended_size TEXT,
  confidence_level TEXT CHECK (confidence_level IS NULL OR confidence_level IN ('high', 'medium', 'low', 'insufficient')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_analysis_history_user_created
  ON public.analysis_history(user_id, created_at DESC);

ALTER TABLE public.analysis_history ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view own analysis history"
  ON public.analysis_history FOR SELECT
  USING (auth.uid() = user_id);

CREATE POLICY "Users can insert own analysis history"
  ON public.analysis_history FOR INSERT
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can delete own analysis history"
  ON public.analysis_history FOR DELETE
  USING (auth.uid() = user_id);
