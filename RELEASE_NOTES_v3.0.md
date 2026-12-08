# MINE MILITIA v3.0 — Battle Room Lobby

## Changes
- Reworked the online lobby into two distinct Blue Team and Red Team panels.
- Added four visible player slots per team (eight total).
- Player cards show the soldier portrait, player name, host marker, and ready state.
- Added team occupancy counts and clearer deployment/ready messaging.
- Enlarged and retitled the room panel as BATTLE ROOM.
- Updated visible build labels to 3.0.

## Preserved
- Existing ENet host/join/disconnect flow.
- Existing server-authoritative lobby snapshot and team assignment behavior.
- Host-only match start and all-player-ready requirement.
- Existing map and mode selection controls.

## Limitations
- This remains a source-level UI update. It has not been run in the Godot editor/runtime in this environment.
- Room discovery, public matchmaking, invite codes, and persistent accounts are not implemented.
