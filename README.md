# Neon Hunters: Ultimate

An original cyberpunk 2D run-and-gun game foundation for Android, built with Godot 4. It is inspired by the broad genre and side-scrolling feel of classic arcade action games; it does not reuse Huntdown's copyrighted characters, art, music, levels, or story.

## What's in this first playable slice

- Landscape 960×540 game viewport with mobile-friendly scaling.
- Chunky, hard-edged pixel-style visuals drawn in code.
- Side-scrolling city district, player movement, jumping and shooting.
- Enemy pursuit and ranged attacks, damage, health, score and hit effects.
- Grenades with area damage.
- A heavy enforcer boss at the end of the district.
- Touchscreen controls plus keyboard controls for desktop testing.
- Mission clear / game over flow and a simple next-mission loop.

## Run it

1. Install **Godot 4.3 or newer** (standard build).
2. Open `project.godot` in Godot Project Manager.
3. Press **F6** (run current scene) or **F5** (run project).

Desktop controls: A/D or arrow keys to move, Space/W/Up to jump, J/Ctrl to fire, K to throw a grenade. On Android, use the on-screen controls.

## Export an Android APK

1. Install Godot export templates matching your Godot version.
2. Install Android Studio / Android SDK and configure the Android SDK path in Godot Editor Settings.
3. In Project → Export, add an Android preset, set a unique package name (for example `com.yourstudio.neonhuntersultimate`), configure signing for release, and export.
4. Test the APK on multiple Android screen sizes and touch layouts before publishing.

This environment did not have the Godot editor, Android SDK, or export templates installed, so this source project is **not an APK yet**. No APK build is claimed.

## Next production milestones for a full commercial-scale game

- Replace procedural placeholder sprites with finished original sprite sheets and frame animations.
- Build and balance a 20+ mission campaign with distinct handcrafted maps and boss encounters.
- Add the three fully animated playable characters, weapon inventory, upgrades, save data, pause/options, audio, localization, accessibility and QA.
- Optimize touch controls, frame pacing, memory use, and Android device compatibility.

The current package is a playable prototype foundation, not the finished 20-level commercial game.
