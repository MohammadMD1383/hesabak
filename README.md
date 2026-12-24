# حسابک | Hesabak

Easy, offline-first debt and expense sharing with friends — designed with Material 3 Expressive, full Persian (Jalali/Shamsi) & English support, and Android 17 (API 37) compatibility.

## Highlights

- **Material 3 Expressive UI**: Tonal color palettes, morphing Material shapes, spring-physics motion, wavy balance indicators and container transforms, with light & dark modes. Pick from 4 accents (Emerald, Indigo, Amber, Rose) or follow the Material You wallpaper color on Android 12+. Bundles **Google Sans Flex** and **Vazirmatn** for fully offline typography, and respects the system "remove animations" setting.
- **Home Financial Dashboard**: Net balance hero with a wavy receivables-vs-payables bar, instant Toman ⇄ Rial toggle, search, connected filter buttons (`All`, `Owed`, `Owing`, `Settled`), smart sorting, pinned contacts, shape-and-color avatars, and a **Financial Insights** tab.
- **Chat-Style Ledger**: Jalali (Shamsi) & Gregorian date separators, quick-amount increment chips, live Persian & English amount-in-words preview, Shamsi (or Gregorian) date picker for backdating, 1-tap **Quick Settle**, **Copy Account Statement** for messaging apps, in-chat search/filters, duplicate & full edit (amount, currency, type, date, note), and running balance inspection up to any entry.
- **Offline Backup & Restore**: Android 17 Scoped Storage (SAF) compatible `.db` export/import with SQLite integrity verification and instant live reload.

## Android & CI/CD Setup

- Targets **Android 17 (API 37)** (`compileSdk = 37`, `targetSdk = 37`, `minSdk = 24`) with edge-to-edge UI and predictive back enabled.
- Automated GitHub Actions workflow (`.github/workflows/android-ci.yml`) runs `flutter analyze`, `flutter test`, and builds universal APK, split-per-ABI APKs, and AAB on every push to `main`/`master` and publishes GitHub Releases on `v*` tags.

### Required GitHub Actions Secrets for Signed Releases

Add these secrets under **Settings → Secrets and variables → Actions**:

| Secret | Description |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | Base64-encoded contents of your `.jks` keystore file (`base64 -w0 your-key.jks`) |
| `ANDROID_KEYSTORE_PASSWORD` | Keystore password (`storePassword`) |
| `ANDROID_KEY_PASSWORD` | *(Optional)* Key password — automatically falls back to `ANDROID_KEYSTORE_PASSWORD` for PKCS#12 keystores |
| `ANDROID_KEY_ALIAS` | *(Optional)* Key alias (`upload`) — automatically detected from the keystore if omitted |
