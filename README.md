# NEON HUNTERS: ULTIMATE

An original offline cyberpunk run-and-gun game for Android, built with Godot 4.3. The project uses original characters, enemies, environments, gameplay, and synthesized soundtrack and effects.

## Play modes

- **Story:** 24 saved operations across eight environment palettes. Every second operation ends with a boss encounter. Field upgrades carry through the campaign, and progress is saved on the device.
- **Survival:** Endless enemy waves with a local high score.
- **Boss Rush:** Twelve boss encounters in sequence.

## Game content

- Three playable hunters: Shadow, Titan, and Rex-9, each with different movement, resilience, and a special ability.
- Twenty-five selectable weapons with distinct fire rates, shot patterns, piercing, and blast effects.
- Thirty named enemy variants using six combat archetypes, plus twelve bosses with different stats, attack patterns, and two-phase behavior.
- Eight themed environments with distinct palettes, skyline dressing, floor hazards, platforms, and saveable campaign progression.
- Touchscreen controls with an in-game layout editor for moving and resizing buttons, left-handed layout, and visibility controls; Bluetooth/gamepad support and desktop keyboard controls.
- A first-run field tutorial for movement, jumping, firing, weapon switching, and hunter abilities. It can be skipped at any time.
- Original synthesized background music, radio cues, and combat sound effects. The game runs offline after installation.

The current build uses detailed original pixel-art environment plates across all eight zones, custom sprites for all three hunters, a three-type enemy sprite sheet, and Iron Warden boss art. Mission layouts, hazards, HUD elements, pickups, and combat effects are assembled and drawn at runtime.

## Run on a computer

Open `project.godot` with Godot 4.3 and run the project. Keyboard controls are listed in `CONTROLS.txt`.

## Build and install the Android APK

The repository's GitHub Actions workflow exports a debug APK whenever a change reaches `main`. Open the latest **Build Android APK** run, download the `NeonHuntersUltimate-Android-APK` artifact, extract it, and install `NeonHuntersUltimate.apk` on the phone. Android may ask you to allow installation from the browser or file manager.

The APK is for testing and personal play. A Play Store release needs a private signing key and additional release preparation; never commit signing keys or passwords to the repository.

