# Install NEON HUNTERS: ULTIMATE on Android

The GitHub repository builds a debug APK through its Android QA workflow. No computer or Android development environment is needed on the phone.

1. Open the repository's **Actions** tab on GitHub.
2. Select the latest successful **Build Android QA APK** run.
3. Download the `NeonHuntersUltimate-Android-QA-APK` artifact.
4. Extract the downloaded ZIP and tap `NeonHuntersUltimate.apk` to install.
5. If Android asks, allow your browser or file manager to install this APK, then reopen the installer.

The APK is a debug build for testing and personal play. It is not the production Google Play bundle.

## Build a fresh APK

Pushing a commit to `main` automatically starts the workflow. The GitHub Actions run exports the Android APK and keeps the artifact for 14 days.

## Google Play build

The repository also has a manual **Build signed Google Play AAB** workflow. It needs an upload keystore stored as GitHub Actions secrets. See [the release checklist](docs/google-play-release-checklist.md) before running it. Do not use the debug APK as a store upload.
