extends RefCounted
## Desk furniture only. Device controls and RGB are existing game nodes.
## GLBs are local to the existing desk origin and have optional PCCradle group.
const PATH := "res://apartment_preview/room/models/desks/desk_"
const KEYS := ["00_low", "00_middle", "00_high", "01", "02", "03", "04"]
static func asset(key: String) -> PackedScene:
	if not key in KEYS: return null
	var path := PATH+key+".glb"
	if not ResourceLoader.exists(path, "PackedScene"): return null
	return ResourceLoader.load(path, "PackedScene") as PackedScene
