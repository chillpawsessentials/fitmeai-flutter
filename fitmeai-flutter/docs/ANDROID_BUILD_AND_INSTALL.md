# FitMeAI Android Build & Installation Guide

## Prerequisites
- Flutter SDK (stable, 3.24+ / Dart 3.4+)
- JDK 17
- Android SDK (API 35 / API 34, Build Tools 35.0.0)
- Git

## 1. Install Dependencies & Verify
```bash
flutter pub get
flutter analyze
flutter test
```

## 2. Configure Production Release Signing (For Play Store / Distribution)
For testing on your own phone, Gradle falls back to debug signing if `android/key.properties` is absent. For an official release keystore:
```bash
keytool -genkey -v -keystore android/app/fitmeai-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias fitmeai
```
Create `android/key.properties` (excluded from Git):
```properties
storePassword=YOUR_STORE_PASSWORD
keyPassword=YOUR_KEY_PASSWORD
keyAlias=fitmeai
storeFile=fitmeai-release.jks
```

## 3. Build the Release APK
With `.env` configured:
```bash
flutter build apk --release --dart-define-from-file=.env
```
Or without embedding `.env` (connect Supabase project inside the app's setup card):
```bash
flutter build apk --release
```

### Exact Release APK Location
```
build/app/outputs/flutter-apk/app-release.apk
```

### Alternative: Free Cloud Build via GitHub Actions
This repository includes `.github/workflows/android-release.yml`. Push to GitHub, optionally add `SUPABASE_URL` and `SUPABASE_ANON_KEY` in **Repository Secrets**, and download `fitmeai-android-release-apk` from the **Actions** tab.

## 4. Install & Test on a Real Android Phone
### Option A: USB Installation via ADB
1. On your Android phone, open **Settings -> About phone** and tap **Build number** 7 times to enable **Developer options**.
2. In **Developer options**, enable **USB debugging**.
3. Connect the phone via USB and run:
   ```bash
   adb install -r build/app/outputs/flutter-apk/app-release.apk
   ```

### Option B: Direct APK File Transfer
1. Copy `build/app/outputs/flutter-apk/app-release.apk` to your phone (USB file transfer, Google Drive, or local share).
2. Tap the APK in your phone's **Files** app.
3. Allow **Install unknown apps** for your file manager when prompted, then tap **Install**.

## 5. Required Android Permissions
- `INTERNET`: Communicates securely over HTTPS with Supabase and product pages.
- `CAMERA`: Optional camera capture for front/side body profile photographs.
- `READ_MEDIA_IMAGES` (Android 13+) / `READ_EXTERNAL_STORAGE` (Android 12 and below): Gallery photo selection.
