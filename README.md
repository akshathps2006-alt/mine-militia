# MINE MILITIA v4.2

Original 2D cartoon jetpack arena shooter, built with Godot 4.3. All art and sound are generated in code.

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

Four maps (Hangar, Outpost, Ruins, Frostpeak), five weapons (pistol, assault, shotgun, sniper, rocket).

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
| `scripts/art.gd`, `scripts/scenery.gd`, `scripts/sfx.gd` | Vector sprites, backgrounds and terrain, sound |

## Test
```
godot --headless --editor --path . --quit
godot --headless --path . --script tests/smoke.gd
godot --headless --path . --script tests/abilities.gd
godot --headless --path . --script tests/net.gd -- host &
godot --headless --path . --script tests/net.gd -- join
```

## Android APK
GitHub → **Actions** → **Build MINE MILITIA Android APK** → open the run → **Artifacts**.
Each build is signed with a new debug key, so uninstall the old app before installing a new one.

## Limitations
LAN only (no matchmaking, relay or accounts). No anti-cheat: each player's movement is trusted. No players joining mid-match.
