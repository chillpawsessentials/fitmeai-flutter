-- FitMeAI MASLA 2 (a) — Pre-loaded brand size charts
-- Stores verified, brand-published body-measurement charts so the
-- analyze-product-url edge function can fall back to them when a store
-- blocks the page fetch (HTTP 403) or loads its chart dynamically.

CREATE TABLE IF NOT EXISTS public.brand_size_charts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  brand TEXT NOT NULL,
  category TEXT NOT NULL CHECK (category IN ('dress', 'top')),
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
  source TEXT NOT NULL DEFAULT 'brand_official_chart',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (brand, category, size_label)
);

CREATE INDEX IF NOT EXISTS idx_brand_size_charts_lookup
  ON public.brand_size_charts(brand, category, size_order);

CREATE TRIGGER set_brand_size_charts_updated_at
  BEFORE UPDATE ON public.brand_size_charts
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.brand_size_charts ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Authenticated users can read brand size charts"
  ON public.brand_size_charts FOR SELECT
  TO authenticated
  USING (true);

GRANT SELECT ON public.brand_size_charts TO authenticated;

INSERT INTO public.brand_size_charts
  (brand, category, size_label, size_order, measurement_basis,
   bust_min_cm, bust_max_cm, waist_min_cm, waist_max_cm,
   hips_min_cm, hips_max_cm, source)
VALUES
  ('zara', 'dress', 'XXS', 0, 'body_chart', 80, 80, 58, 58, 86, 86, 'brand_official_chart'),
  ('zara', 'dress', 'XS',  1, 'body_chart', 82, 82, 62, 62, 90, 90, 'brand_official_chart'),
  ('zara', 'dress', 'S',   2, 'body_chart', 86, 86, 66, 66, 94, 94, 'brand_official_chart'),
  ('zara', 'dress', 'M',   3, 'body_chart', 90, 90, 70, 70, 98, 98, 'brand_official_chart'),
  ('zara', 'dress', 'L',   4, 'body_chart', 96, 96, 76, 76, 104, 104, 'brand_official_chart'),
  ('zara', 'dress', 'XL',  5, 'body_chart', 102, 102, 82, 82, 110, 110, 'brand_official_chart')
ON CONFLICT (brand, category, size_label) DO NOTHING;
