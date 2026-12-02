# FitMeAI

**Your Perfect Fit Starts Here — Shop Smarter, Return Less!**

FitMeAI is a consumer-facing Android application built with Flutter, Dart, Material 3, and Supabase that helps women determine which clothing size fits their body best for women's dresses and tops across brands and individual products.

## Key Capabilities
- **Authentication & Privacy**: Email/password sign-up, login, logout, forgot/reset password deep links, session persistence, and full account + personal data deletion.
- **Customer Body Profile**: Mandatory height, optional weight, explicit photo consent, separate Front-Facing and Side-Facing full-body photo upload (camera & gallery), reference pose guides, client & server validation, and private Supabase Storage (`body-photos`).
- **Modular AI Body Measurement Engine**: Dedicated Supabase Edge Function (`analyze-body-measurements`) with a swappable computer-vision provider interface. Never fabricates measurements when no CV model is configured; supports verified manual entry.
- **Product URL Analyzer**: Server-side & client-fallback parser that respects `robots.txt` and anti-bot policies, extracts product metadata, fabric composition, stretch, cut/fit, and product-specific size charts—with seamless manual size chart input when a store blocks bots or loads charts dynamically.
- **Fit Intelligence Engine**: Evaluates every available size against customer measurements, fabric stretch, cut/intended fit, and category weighting (`dress` vs `top`), returning recommended size, alternative size, tight/regular/relaxed feel, compatibility score, confidence level, measurement-by-measurement comparison, missing info warnings, and an honest disclaimer.

## Project Structure
- `lib/core/` — App config, Material 3 theme, US/Metric unit converter, validators, image validation
- `lib/data/` — Models and Supabase services (Auth, Profile, Private Photo Storage, Body Analysis, Product Analysis, Fit Recommendation, Account Deletion)
- `lib/domain/` — Pure-Dart Fit Intelligence Engine and robots.txt-respecting Product Page Parser
- `lib/presentation/` — AppState controller, pose guides, Splash, Auth, Dashboard, Body Profile, Product URL Analyzer, Manual Size Chart Editor, Result Screen, History, Settings
- `supabase/` — PostgreSQL migrations, RLS policies, private storage policies, and Edge Functions
- `test/` — Unit and widget tests
- `docs/` — [Supabase Setup](docs/SUPABASE_SETUP.md) & [Android Build & Install](docs/ANDROID_BUILD_AND_INSTALL.md)
