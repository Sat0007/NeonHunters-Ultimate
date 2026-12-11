# Google Play release checklist

## Release build

- [x] Android QA APK preset uses a Gradle build and targets Android 16 / API 36.
- [x] Play Store preset exports an Android App Bundle (AAB), targets API 36, and disables internet access and automatic save backup.
- [x] Signed release workflow reads the upload key only from GitHub Actions secrets.
- [ ] Confirm `com.neonhunters.ultimate` is available for the Play app and keep the package name fixed after setup.
- [ ] Create an RSA upload keystore locally, protect it, and make at least one secure offline backup. Use the same password for the keystore and alias because Godot's Android exporter expects them to match.
- [ ] Add these repository Actions secrets: `ANDROID_UPLOAD_KEYSTORE_BASE64`, `ANDROID_UPLOAD_KEYSTORE_PASSWORD`, and `ANDROID_UPLOAD_KEY_ALIAS`. Never commit the keystore or its password.
- [ ] Run **Build signed Google Play AAB** from GitHub Actions and download `NeonHuntersUltimate-Google-Play-AAB`.
- [ ] Enroll the app in Play App Signing when the Play Console prompts for it; Google holds the app-signing key, while the developer keeps the upload key.

On Windows, create a key with the JDK's `keytool` and encode the keystore for the GitHub secret with:

```powershell
keytool -genkeypair -alias neonhuntersupload -keyalg RSA -keysize 2048 -validity 10000 -keystore neon-hunters-upload.jks
[Convert]::ToBase64String([IO.File]::ReadAllBytes(".\neon-hunters-upload.jks"))
```

Keep the printed Base64 value private while adding it as a GitHub Actions secret.

## Store setup

- [ ] Replace publisher and support-email placeholders in `privacy-policy.html`, then host the page at a public, stable HTTPS URL and enter that URL in Play Console.
- [ ] Complete Data safety from the final package and current SDK/manifest. The current game code saves only local progress, settings, and scores and has no analytics or ads; recheck the final bundle before declaring that no data is collected or shared.
- [x] Create the 512 × 512 store icon and 1024 × 500 feature graphic in `store-assets/`.
- [ ] Capture genuine screenshots from the final phone build; the store artwork must not be presented as gameplay screenshots.
- [ ] Review the generated store artwork and all other included art, fonts, audio, and assets for commercial-use rights before publishing.
- [ ] Review the listing draft in `google-play-listing.md`; choose category, price, countries, contact details, age target, and store description.
- [ ] Complete the content-rating questionnaire, target-audience declaration, app-access section, ads declaration, and any required account/payment details.
- [ ] Confirm rights to every art, font, audio, and other asset used in the release.

## Device and policy checks

- [x] Add an in-game Privacy screen with the local-save and no-network data summary, plus a link to the online policy draft.
- [ ] Install the signed build from a Play testing track on multiple real Android phones; verify launch, tutorial, touch buttons, pause/resume, music/effects, save/load, orientation, backgrounding, and app update behavior.
- [ ] Fix all freezes and crashes, and confirm gameplay and performance on both lower- and higher-end devices before requesting production access.
- [ ] If this is a personal developer account created after November 13, 2023, run the required closed test with at least 12 testers continuously opted in for 14 days before applying for production access.
- [ ] Review Play Console pre-launch reports and resolve policy or device-compatibility warnings.

The project's current CI and signing setup produces the candidate bundle; it does not publish the game or replace Play Console review, testing, rights review, and developer-account requirements.
