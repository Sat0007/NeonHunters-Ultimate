# NEON HUNTERS: ULTIMATE

An offline cyberpunk run-and-gun game for Android. The project remains compatible with Godot 4.3+; Android release exports use Godot 4.7.2 and Android 16 / API 36.

## Play modes

- **Story:** 24 saved operations across eight environment palettes. Every second operation ends with a boss encounter. Field upgrades carry through the campaign, and progress is saved on the device.
- **Survival:** Endless enemy waves with a local high score.
- **Boss Rush:** Twelve boss encounters in sequence.

## Game content

- Three playable hunters: Shadow, Titan, and Rex-9, each with different movement, resilience, and a special ability.
- Twenty-five selectable weapons across five upgrade tiers, with distinct fire rates, shot patterns, piercing, and blast effects.
- Combat drops include weapon upgrades, medkits, shards, rapid fire, damage overcharge, shields, grenade kits, and a pickup magnet. Bosses drop guaranteed rewards.
- Thirty named enemy variants using six combat archetypes, plus twelve bosses with different stats, attack patterns, and two-phase behavior.
- Eight themed environments with distinct palettes, skyline dressing, floor hazards, platforms, and saveable campaign progression.
- Touchscreen controls with an in-game layout editor for moving and resizing buttons, left-handed layout, and visibility controls; Bluetooth/gamepad support and desktop keyboard controls.
- A first-run field tutorial for movement, jumping, firing, weapon switching, and hunter abilities. It can be skipped at any time.
- Original synthesized background music, radio cues, and combat sound effects. The game runs offline after installation.

The current build uses detailed original pixel-art environment plates across all eight zones, custom sprites for all three hunters, a three-type enemy sprite sheet, and Iron Warden boss art. Mission layouts, hazards, HUD elements, pickups, and combat effects are assembled and drawn at runtime.

## Run on a computer

Open `project.godot` with Godot 4.3 and run the project. Keyboard controls are listed in `CONTROLS.txt`.

## Build and install the Android QA APK

The GitHub Actions workflow exports a debug APK whenever a change reaches `main`. Open the latest **Build Android QA APK** run, download the `NeonHuntersUltimate-Android-QA-APK` artifact, extract it, and install `NeonHuntersUltimate.apk` on the phone. Android may ask you to allow installation from the browser or file manager.

This APK is for testing and personal play. It is not the production Play Store build.

## Prepare a Google Play release

The project includes an API 36 Android App Bundle preset and a manual **Build signed Google Play AAB** workflow. Before running it, create an upload keystore and add the required GitHub Actions secrets described in [the release checklist](docs/google-play-release-checklist.md). Never commit the keystore or passwords.

The checklist also covers the privacy policy, Data safety form, store listing, graphics, rights review, device testing, and Play Console requirements. The policy page and listing text are drafts; replace the marked contact details and capture genuine screenshots from the final game before publishing.
