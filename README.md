# حسابک | Hesabak

Easy, offline-first debt and expense sharing with friends — redesigned with a fluid 2027 glass-and-depth interface, full Persian (Jalali/Shamsi) & English support, and Android 17 (API 37) compatibility.

## Highlights

- **2027 Luminous Ledger UI**: Bundled offline **Vazirmatn** typography with tabular numerals, frosted glass bars, ambient aurora depth, light & dark modes, 4 customizable accent palettes (Emerald, Indigo, Amber, Rose), tactile press feedback, rolling animated balance counters, and sparkle celebrations on settlement.
- **Home Financial Dashboard**: Net balance hero card with animated receivables-vs-payables proportion bar, instant Toman ⇄ Rial toggle, search, filter pills (`All`, `Owed`, `Owing`, `Settled`), smart sorting, pinned contacts, custom gradient avatars, and a **Financial Insights** donut chart sheet.
- **Chat-Style Ledger**: Jalali (Shamsi) & Gregorian date separators, quick-amount increment chips, live Persian & English amount-in-words preview, backdating date picker, 1-tap **Quick Settle**, **Copy Account Statement** for messaging apps, in-chat search/filters, duplicate & full edit (amount, currency, type, date, note), and running balance inspection up to any entry.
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
