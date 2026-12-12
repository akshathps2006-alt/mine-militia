# MINE MILITIA v5.0

Original 2D cartoon jetpack arena shooter, built with Godot 4.3. Art and sound effects are generated in code; the two music loops are original and rendered by `tools/make_music.py`.

## Play
- **Quick Play**: Deathmatch or Team Deathmatch against 5 bots (Easy / Normal / Hard).
- **Survival**: endless waves, 3 lives, a heavy enemy every 5th wave.
- **LAN Multiplayer**: up to 8 players on the same Wi-Fi or hotspot. One hosts, the others type the IP shown on the host's screen.

Matches end at 25 kills or after 4 minutes.

| | Touch | Keyboard / mouse |
|---|---|---|
| Move / fly | Left stick, push up for jetpack | A / D, W or Space |
| Aim / fire | Right stick, push far to fire | Mouse, left click |
| Grenade, grenade type, swap, reload, power, pick up | On-screen buttons | G or right click, T or 1-3, E, R, Q, F |
| Scope | Crosshair button, top left | C |
| Punch (25 HP) | Fist button, appears next to an enemy | V |

Five maps (Hangar, Outpost, Ruins, Frostpeak, Skyfall Keep), five weapons (pistol, assault, shotgun, sniper, rocket).

- **Hiding grass** on every map looks the same as Wu's disguise. Inside it, enemies and bots cannot see you; attacking gives you away for a second.
- **Skyfall Keep** is a large bottomless fortress: drop out of the bottom and you come back in at the top.
- **Scope** steps up one level per tap. Maximum: pistol 3x, assault and shotgun 4x, rocket 6x, sniper 7x.
- **Avatar**: hats, hair, beards, glasses, masks, dresses, colours, pants, shoes and skin tones.
- **Settings**: music, FX sounds, graphics (low / medium / high), custom HUD, aim sensitivity.

## Heroes
| Hero | Ability | Cooldown |
|---|---|---|
| Viper | 4s speed and fire-rate boost | 14s |
| Titan | 4s damage reduction | 16s |
| Phantom | Dash toward aim | 8s |
| Medic | Restore 50 HP | 18s |
| Wu | Turn into grass for 6s; attacking ends it | 40s |
| Ori | Blue flame circle for 5s, steals 3 HP/s from nearby enemies; cannot attack | 50s |
| Luke | Ring heals self and teammates 5 HP/s for 6s | 45s |
| Invi | Invisible for 2.5s | 50s |
| G-on | Shock ball; on hit, no jetpack and -1 HP/s for 5s | 40s |

## Grenades
| Grenade | Effect | How to get it |
|---|---|---|
| Frag | Explosion | Spawn with 3 |
| Smoke | Red cloud for 13s, -15 HP/s to enemies and the thrower inside | Special crates (about 72%) |
| Black hole | 3s pull on everyone nearby, movement is hampered; no direct damage | Special crates (about 28%) |

Tune these numbers in `scripts/data.gd`.

## Code
| File | What it does |
|---|---|
| `scripts/data.gd` | Weapons, heroes, difficulty, maps. Tune the game here. |
| `scripts/game.gd` | Match simulation, bots, networking, world drawing |
| `scripts/hud.gd` | HUD and touch / keyboard input |
| `scripts/main.gd` | Menus, lobby, saved profile, results |
| `scripts/screens.gd` | Settings, HUD editor, avatar wardrobe |
| `scripts/wardrobe.gd` | Every wearable item. Add new clothes here. |
| `scripts/art.gd`, `scripts/scenery.gd`, `scripts/sfx.gd` | Vector sprites, backgrounds and terrain, sound and music |

## Test
```
godot --headless --editor --path . --quit
godot --headless --path . --script tests/smoke.gd
godot --headless --path . --script tests/abilities.gd
godot --headless --path . --script tests/features.gd
godot --headless --path . --script tests/net.gd -- host &
godot --headless --path . --script tests/net.gd -- join
```

## Android APK
GitHub → **Actions** → **Build MINE MILITIA Android APK** → open the run → **Artifacts**.
Each build is signed with a new debug key, so uninstall the old app before installing a new one.

## Limitations
LAN only (no matchmaking, relay or accounts). No anti-cheat: each player's movement is trusted. No players joining mid-match.

## v4.4 additions
AWM, flamethrower, laser, sensor/web/spider bombs, ice wall, title screen, FPS limit. See RELEASE_NOTES_v4.4.md.
