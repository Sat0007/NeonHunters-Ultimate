# Build the Android APK using only your Android phone

This project includes a GitHub Actions cloud-build workflow. Your phone is used to upload the project and download the APK; the actual Android build runs on GitHub's hosted runner.

## Important
The current project is an early playable prototype foundation. This workflow packages the current prototype into an APK; it does **not** add the unfinished 20+ mission campaign, final art, music, or full commercial content. The APK is a debug build for testing, not a signed Play Store release.

## Steps

1. On your Android phone, open https://github.com and sign in (create a free account if needed).
2. Create a repository named `NeonHuntersUltimate` (Public or Private).
3. Choose **Add file → Upload files**.
4. Upload the *contents* of this project folder (not the outer ZIP folder), including `project.godot`, `main.tscn`, `scripts/game.gd`, `export_presets.cfg`, `.github/workflows/android-apk.yml`, and the README/controls files. Preserve the `.github/workflows` folder path. If needed, use your browser's desktop-site mode.
5. Commit the files to the `main` branch.
6. Open the repository's **Actions** tab. Select **Build Android APK** and tap **Run workflow**. A push to `main` also starts a build automatically.
7. When the workflow succeeds, open that run, scroll to **Artifacts**, and download `NeonHuntersUltimate-Android-APK`.
8. Extract the artifact ZIP on your phone. Tap `NeonHuntersUltimate.apk` to install it. If Android asks, allow your browser or file manager to install unknown apps for this installation.

## If the build fails
Open the failed workflow run and share the first red error section here. Do not share passwords, signing keys, or access tokens.

## Play Store release
A Play Store release needs a unique application ID, a release signing keystore, privacy and store assets, device testing, and a signed release build. Keep the keystore and passwords private. Do not commit them to GitHub.
