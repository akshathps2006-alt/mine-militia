# v5.8 - Cloud downloads

- New round CLOUD button on the home screen (under the gun button) opens DOWNLOADS.
- Lists extra packs from the cloud with size, DOWNLOAD / UPDATE / DOWNLOADED and DELETE, plus a progress bar.
- Downloads are verified (SHA-256) before use and loaded automatically at every start. Packs only add data, never code.
- First pack: NEON ARENA map (appears in the MAP picker after download).

## Adding future packs (for the developer)
1. Put `pack.json` (maps) and any big files in `packs_src/<id>/`.
2. `godot --headless --script tools/make_pack.gd -- <id> packs_src/<id> cloud/<id>.pck` prints SHA256 and SIZE.
3. Add an entry to `cloud/manifest.json` (id, name, desc, size, version, sha256, url) and push. Files over 100 MB need a host other than the git repo.
