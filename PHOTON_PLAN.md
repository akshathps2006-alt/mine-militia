# Photon Fusion experiment (branch `photon-experiment`)

This branch is a SANDBOX. The game on `v4-rebuild` (v8.9) is not touched and keeps shipping from there.

Facts checked (Godot asset store + Photon pages, Jan 2027):
- Photon Fusion 3 for Godot: free plan 100 CCU, GDScript bindings exist (C# optional), Godot 4.6 to 4.8.x required.
- The SDK is a ~33 MB download from the Godot asset store page; Photon dashboard account needed for the app id.
- Not yet known: whether signup accepts a RuPay card (or needs any card), how host/shared-authority maps onto our peer-simulated game.

Steps:
1. Upgrade project to Godot 4.6 on this branch; run all test suites.  DONE (desktop): project loads on 4.6-stable with no script errors and all 22 headless suites pass. NOT yet done: Android export on 4.6 (CI still uses 4.3 and does not run on this branch, so it cannot touch releases); needs workflow, templates, Gradle/SDK check. 4.6 writes *.uid files (committed here).
2. Add the Photon SDK addon (needs the zip from the user) and a tiny hello-room scene.
3. Map our networking (rpc calls in game.gd, lobby/matchmaker) onto Fusion shared authority.
4. Prove 2 phones in one room; only then decide about a full port.
