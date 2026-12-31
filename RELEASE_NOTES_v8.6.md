# MINE MILITIA v8.6

- **Update download fixed (again, properly)**: on Android the update now downloads with the phone's own network stack (a Java background download inside the game), not the engine's HTTP code that stalled at 0%.
- While connecting, the pop-up now shows what it is doing and for how long. After 12 seconds without data a **DOWNLOAD IN BROWSER** button appears as a safe fallback.
- The engine downloader also handles empty redirect replies now.

Note: phones on v8.4 or older still have the old downloader. Install v8.6 once from the GitHub release page; later updates then happen inside the game.
