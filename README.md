# Vault App (Flutter)

Personal encrypted vault. Original code, no third-party app code used.

## Features (v0.1)
- 6-digit PIN + fingerprint / Face ID unlock
- Fake PIN: opens a separate, empty decoy vault
- Files and notes encrypted with AES-256-GCM (file index too)
- Keys kept in Android Keystore / iOS Keychain
- PIN stored as PBKDF2-SHA256 hash (150k iterations), lockout after 5 wrong tries
- Auto-lock when app goes to background

## Run
```
flutter create --project-name vault_app --org com.example .
flutter pub get
flutter run
```
(`flutter create .` generates the android/ and ios/ folders around the existing lib/ and pubspec.yaml. Keep our pubspec.yaml if it asks.)

### Platform setup
- Android: in `android/app/build.gradle` set `minSdkVersion 23`. In `MainActivity.kt`
  change base class to `FlutterFragmentActivity` (needed by local_auth).
  Add to `AndroidManifest.xml`: `<uses-permission android:name="android.permission.USE_BIOMETRIC"/>`
- iOS: in `ios/Runner/Info.plist` add `NSFaceIDUsageDescription` with a short reason text.

## Known limits / next steps
- Files are encrypted whole in memory: fine for photos/documents, heavy for big videos (next: chunked encryption).
- Importing copies the file; the original stays in your gallery until you delete it yourself.
- No export, video/PDF preview, intruder selfie or backup yet.
- Add Android FLAG_SECURE to block screenshots / recent-apps preview.
