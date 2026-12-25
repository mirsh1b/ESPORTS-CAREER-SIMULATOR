# ESPORTS CAREER SIMULATOR facepack
Optional portraits are read from `user://facepack/npc_ID.webp`, or bundled `res://assets/facepack/npc_ID.webp` when present. User files take priority. No online requests occur in the game. Restart after changing the pack. Existing SVG art remains the fallback; alternate accounts do not resolve to their owner's portrait.

Windows: `%APPDATA%/Godot/app_userdata/From FACEIT to Legend/facepack`.
Linux: `~/.local/share/godot/app_userdata/From FACEIT to Legend/facepack` (unless XDG_DATA_HOME overrides it). The existing storage-directory name is intentionally retained for save and facepack compatibility; do not rename it.

Install Python Pillow, then run from the project root:
```
python -m pip install Pillow
python tools/build_facepack.py --output "PATH_TO_FACEPACK"
```
The downloader uses only the explicit Commons file manifest, stores per-photo attribution beside the portrait, and reports failures. Some available photos are archival, not current roster photos. Do not remove attribution or substitute random people for fictional players.

Biography data is in scripts/player_bio.gd and scripts/player_lore_catalog.gd. VERIFIED contains individually sourced real-world text. REFERENCE combines public reference data (from data/real_player_birthdays_sources.json and the existing streamer catalogue) with explicitly labelled simulation roles; it does not invent real-life events. FICTION uses stable ID-specific story combinations, plus four custom biographies. Real-world source dates are not treated as current Elo or team membership. All 1030 original players have bilingual text; future generations also receive a stable fictional biography. Alternate accounts remain private. Optional portrait downloads are manual-only during the lore pass.

Lore coverage: 396 individually sourced real-player and streamer biographies, 0 reference-only profiles, 634 fictional biographies (4 custom, 630 distinct generated combinations). All biographies are bilingual. Quality passes: 101 selected career histories expanded with direct HLTV articles and player profiles; fictional biographies preserve existing origins, habits and ambitions and gain a stable personality detail. Latest audit: 29 Russian entries below 140 characters, 16 entries still using team ranking snapshots as their primary source. Some lesser-known players still have only match-based or streamer-event summaries; a valid HTTPS link is not proof of every claim. Automated tests enforce identity alignment, uniqueness in both languages and alias privacy. Portrait assets were not changed.

## Bundled 2D portrait pack

52 original AI illustrations are now included in `assets/facepack/` (256×256 WebP): 36 fictional NPCs and 16 priority pros/streamers. Public-figure portraits are artistic interpretations, not verified photo likenesses. See `assets/facepack/manifest.json` for the stable ID mapping. Existing user-supplied photo packs retain priority; the game needs no network to display the bundled artwork. Other NPCs retain their original fallback art.

## Fictional roster portrait sheet 01

Added 50 original fictional player portraits (192×192 WebP), matched by approximate apparent age and biography occupation/style rather than randomly assigned. Each crop is bound to an existing stable NPC ID; no gameplay stats, names, account IDs or biographies were changed. Per-entry dimensions and source tile are recorded in the manifest. Total bundled portraits after this batch: 909. User-provided facepack files still have priority. Godot 4.7.2 imported all 50 assets and decoded 50 unique textures in an isolated resource test. Full game integration is covered by the existing facepack validation workflow.
