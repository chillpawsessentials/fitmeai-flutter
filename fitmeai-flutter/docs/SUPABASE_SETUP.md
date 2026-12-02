# FitMeAI Supabase Setup Guide

FitMeAI is designed to run on the **Supabase Free Tier** with zero paid subscriptions required to start.

## 1. Create a Free Supabase Project
1. Go to [https://supabase.com](https://supabase.com) and create a new project.
2. Note your **Project URL** (`https://<project-ref>.supabase.co`) and **Anon Public Key** from **Project Settings -> API**.
3. Copy `.env.example` to `.env` and fill in `SUPABASE_URL` and `SUPABASE_ANON_KEY`.

## 2. Run Database & Storage Migrations
Using the Supabase CLI (recommended) or the Supabase Dashboard **SQL Editor**:
1. Run `supabase/migrations/001_initial_schema.sql`
   - Creates `profiles`, `body_photos`, `body_measurements`, `products`, `product_size_charts`, `fit_recommendations`, `analysis_history`.
   - Enables strict Row Level Security (RLS) on every table so customers can only access their own records.
   - Creates the `on_auth_user_created` trigger so every registered user automatically gets a profile row.
2. Run `supabase/migrations/002_storage_policies.sql`
   - Creates the **private** `body-photos` bucket (10 MB limit, `image/jpeg`, `image/png`, `image/webp` only).
   - Restricts storage access to `auth.uid()::text = (storage.foldername(name))[1]`.

## 3. Configure Auth Deep Links (Password Reset & Email Confirmation)
In **Authentication -> URL Configuration**:
- Site URL: `com.fitmeai.app://login-callback`
- Additional Redirect URLs:
  - `com.fitmeai.app://login-callback`
  - `com.fitmeai.app://reset-callback`

## 4. Deploy Supabase Edge Functions
Install Supabase CLI and deploy all 4 functions:
```bash
supabase login
supabase link --project-ref <YOUR_PROJECT_REF>
supabase functions deploy analyze-body-measurements
supabase functions deploy analyze-product-url
supabase functions deploy recommend-fit
supabase functions deploy delete-account
```

`SUPABASE_URL`, `SUPABASE_ANON_KEY`, and `SUPABASE_SERVICE_ROLE_KEY` are injected automatically inside Supabase Edge Functions.

## 5. Optional: Configuring the AI Body Measurement Engine
FitMeAI **never fabricates body measurements** and does not use a plain text LLM to guess measurements from photos.

By default (`BODY_CV_SERVICE_URL` unset), `analyze-body-measurements` returns `provider_not_configured` and directs the user to enter verified measurements manually.

To enable automated photo-based measurement estimation later:
1. Deploy a computer-vision body measurement service (free/open-source options: self-hosted Python service using MediaPipe Pose + silhouette segmentation + height calibration, or SMPL/SMPL-X estimation; commercial options: specialized body-scanning APIs such as 3DLook / Bold Metrics / Nettelo).
2. Set the server-side secrets in Supabase (never in the Android app):
   ```bash
   supabase secrets set BODY_CV_SERVICE_URL=https://your-cv-service.example.com/analyze
   supabase secrets set BODY_CV_SERVICE_KEY=your-secret-bearer-token
   ```
3. Your endpoint receives `{ height_cm, weight_kg, front_image_url, side_image_url }` (short-lived 60-second signed URLs) and returns `{ bust_cm, waist_cm, hips_cm, shoulder_width_cm, inseam_cm, uncertainty }`.
