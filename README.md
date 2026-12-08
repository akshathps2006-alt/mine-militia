# MINE MILITIA — Godot Starter v3.1

Original 2D cartoon arena shooter prototype with an initial online lobby flow.

## v3.1 additions
- Dedicated offline Survival mode from the main menu; no online room or internet connection is required.
- Endless survival waves, progressing every five kills, with increasingly durable and faster-attacking enemies.
- Survival HUD displays wave, kills, deaths and enemy count.

## v1.0 additions
- Player profile name field (up to 16 characters).
- Online room roster showing connected players, team and ready state.
- Ready-up / not-ready toggle.
- Blue/Red team selection in the lobby.
- Host-only start button; host is blocked from starting until every connected player is ready.
- Team assignments at match start now use lobby selections rather than peer-ID parity.
- Remote player name labels above their characters.

## Existing prototype features
- Dual touch sticks, keyboard controls, jump and jetpack.
- Four weapon prototypes, hero abilities, bots, grenades and pickups.
- ENet host/join, host-coordinated match start, host-authoritative PvP damage, basic network grenade damage, weapon pickup claims, ammo checks and Team Deathmatch score.

## Known limitations
- The lobby is a lightweight in-game panel, not a separate polished scene.
- No invite codes, public matchmaking, account profiles, chat, party system or persistent player identities.
- Team selection is per-player but has no balancing enforcement.
- Remote names and ready/team states are exchanged through the host; reconnect persistence is not implemented.
- Reload timing and grenade inventory still need full server authority.
- Bots remain local to each device; they are not shared online.
- Match results are basic and no rematch voting flow is implemented.
- No relay service, dedicated server, anti-cheat or production backend.
- Same-Wi-Fi testing requires UDP port 8910 to be allowed. Internet play across networks needs port forwarding or a relay/VPS.

## Run
1. Install Godot 4.x.
2. Import this folder as a Godot project.
3. Run `project.godot`.

## Network test
1. Launch the host and press **HOST ROOM**.
2. Each player enters a display name, joins the host, chooses a team and presses **READY UP**.
3. The host also presses **READY UP**.
4. The host starts only when every connected player is ready.
5. Confirm the chosen team and display names appear in the match.

## v2.0 visual update
- Weapon-specific muzzle flash shapes and colors for pistol, assault rifle, shotgun and sniper.
- Weapon-specific drawn barrel proportions.
- No weapon balance or network-authority changes.

## Build status
Source project only. Godot was not available in this environment, so this version has not been compiled or runtime-tested. No Android APK is included.


## Android APK export (prepared, not yet built)
An Android export preset is included in `export_presets.cfg`:
- App name: MINE MILITIA
- Package ID: `com.minemilitia.game`
- ABI: arm64-v8a
- Minimum Android API: 23
- Output path: `build/MINE_MILITIA-debug.apk`

To create the APK:
1. Install the matching Godot 4.3 stable editor and its **Export Templates**.
2. Install Android Studio / Android SDK, Android build-tools, platform-tools, and JDK 17.
3. In Godot, open **Editor → Editor Settings → Export → Android** and configure the Java SDK path and Android SDK path.
4. Open **Project → Export**, select **Android**, and click **Export Project**. For a test install, export a debug APK.
5. Copy `build/MINE_MILITIA-debug.apk` to your Android phone and install it. If Android blocks it, allow installation from that file manager.

This environment did not contain Godot, Android SDK, or Android export templates, so an APK could not be compiled here. The included preset only prepares the project for export; it is not an APK. The game has also not been compiled or runtime-tested.


## One-tap cloud APK build (no laptop required)
The repository includes `.github/workflows/android-apk.yml`. After the project is uploaded to a GitHub repository:
1. Open the repository in GitHub on your phone.
2. Tap **Actions** → **Build MINE MILITIA Android APK**.
3. Tap **Run workflow** (or let a push to `main` / `master` start it).
4. Wait for the run to finish successfully.
5. Open the completed run, scroll to **Artifacts**, and download `MINE-MILITIA-Android-APK`. Extract the APK from the downloaded artifact ZIP.

The workflow uses a cloud runner image with Godot 4.3 and Android export tooling. A successful workflow run is required before an APK exists. This workflow has been prepared but has not yet been run against GitHub.


## v1.2 Battlefield Art Pass

See `RELEASE_NOTES_v1.2.md` for the rendering changes and validation status. This source update has not yet been validated in the Godot 4.3 editor/runtime.


Latest iteration: **v1.9 — Weapon Animation & Reload Feedback**. See `RELEASE_NOTES_v1.9.md`. Godot runtime validation is pending.


## v2.2 — Battlefield atmosphere pass
- Added layered cloud banks and a soft sun glow to deepen the sky.
- Added scattered ground stones and scrub details for a less repetitive battlefield floor.
- Decorative additions are draw-only and do not alter collision, movement, damage or networking.


## v2.3 — Battlefield props pass
- Added map-specific decorative cargo props, sandbag emplacements and broken masonry.
- Props are visual only; collision and gameplay behavior are unchanged.
- Godot runtime validation remains pending.


## v2.4 — Environmental lighting pass
- Added soft atmospheric depth bands.
- Added map-specific decorative lighting for Hangar, Outpost and Ruins.
- Added subtle contact shadows beneath platforms.
- No collision, movement, weapon, damage or network behavior changes.

## v2.6 visual update
- Added team-color shoulder tabs, chest insignia and helmet stripe for clearer blue/red identification.
- Reinforced shoulder-cap and chest-armor details improve character silhouettes.
- Local and remote soldier accents follow lobby team assignments; bots use a neutral accent.


## v2.6 — Main Menu & Multiplayer Lobby Redesign
- Replaced the previous single-column setup screen with a profile-focused home screen inspired by the supplied layout: left navigation shortcuts, central soldier/profile area, and prominent Quick Play / Play Online / Play Local actions.
- Added a dedicated online lobby panel with player name, mode/map selection, ready state, team selection, player roster, host/join/disconnect controls, network status, and host-only match start.
- Kept the existing ENet lobby and match-start rules; this is a UI redesign, not a claim of fully production-ready online matchmaking.


## v3.0 — Profile & Lobby Cards
- Editable local player display name and selectable avatar glyph styles.
- Individual multiplayer roster cards show team color, host status and ready state.
- These profile fields are local prototype data; persistent accounts and unlockable skins are not implemented.


## v3.0 — Illustrated Soldier Preview
- Added a reusable procedural soldier portrait drawing for the home profile.
- Hero class changes update the preview accent color.
- Multiplayer roster cards now include compact team-colored soldier portraits.
- No weapon, movement, damage, or network authority rules were intentionally changed.

Validation note: source/archive checks only; Godot editor/runtime validation has not yet been performed.


## v3.0 Main Menu Visual Refinement
See `RELEASE_NOTES_v3.0.md` for the latest menu backdrop and layout pass.
