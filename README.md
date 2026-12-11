# Lockbox (Flutter vault app)

Personal encrypted vault. Original code, no third-party app code used.

## Features (v0.2)
- 6-digit PIN or password, fingerprint unlock (optional)
- Fake PIN/password: opens a separate empty decoy vault
- Pictures / Videos / Files / Notes sections, Recycle Bin
- Files, file index and notes encrypted with AES-256-GCM; keys in Android Keystore
- Lockout after 5 wrong tries
- Auto-lock delay (immediately / 15s / 30s / 1m / 5m / never)
- Block screenshots + recent-apps preview (Android)
- Intruder selfie on wrong PIN (encrypted, viewable in Advanced > Intruder log)

## Build APK without installing anything
Push this folder to a GitHub repo (branch main). The workflow in
.github/workflows/build-apk.yml builds the APK; download it from the Actions run
under Artifacts (vault-apk).

## Run locally
    flutter create --platforms=android --project-name vault_app --org com.example .
    cp android_overrides/MainActivity.kt android/app/src/main/kotlin/com/example/vault_app/
    flutter pub get && flutter run
(also set minSdk 23 and add CAMERA + USE_BIOMETRIC permissions, as the workflow does)

## Not yet done
- Pattern lock, recovery question, folders, slideshow, video player, thumbnails
- Private camera, private browser, disguise icon, backup/restore
- Chunked encryption for big videos (files are encrypted whole, in memory)
