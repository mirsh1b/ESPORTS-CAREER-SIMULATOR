extends RefCounted

## Live server slots are permanent; saved comparison-window codes are append-only.
## In old careers the third comparison code meant Ancient. It never means Dust II.
const MIRAGE := "de_mirage"
const INFERNO := "de_inferno"
const DUST := "de_dust2"
const IDS := [MIRAGE, INFERNO, DUST]
const NAMES := ["MIRAGE", "INFERNO", "DUST II"]
const TITLES := ["Mirage", "Inferno", "Dust II"]
const ARCHIVE := ["MIRAGE", "INFERNO", "ANCIENT", "DUST II"]
const WINDOW_CODES := [0, 1, 3]

# Old mail may contain the label, slug, or pre-rotation Ancient. Resolve only
# navigation requests this way. Do not change any historical map names.
static func server_for(value: String) -> int:
	var key := value.strip_edges().to_lower().trim_prefix("de_").replace(" ", "").replace("_", "")
	match key:
		"mirage": return 0
		"inferno": return 1
		"dust2", "dustii", "ancient": return 2
	return -1

static func session_id(session: Dictionary) -> String:
	# The connected server, not the tab, label or a previously viewed stage,
	# owns the map. This also handles a pre-rotation save that lacks a slug.
	var index := int(session.get("server", -1))
	if index >= 0 and index < IDS.size(): return IDS[index]
	var legacy := server_for(str(session.get("map_id", session.get("map", ""))))
	return IDS[legacy] if legacy >= 0 else DUST

static func history_label(session: Dictionary) -> String:
	if not str(session.get("map", "")).is_empty(): return str(session.map)
	var index := int(session.get("server", -1))
	if index < 0 or index >= IDS.size(): return "—"
	if not session.has("map_id"): return ARCHIVE[index]
	return NAMES[index]
