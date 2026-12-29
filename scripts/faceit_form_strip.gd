extends Control
## Recent FACEIT results, oldest to newest. One draw call site per player.
const Recent = preload("res://scripts/faceit_recent_stats.gd")
const HIGH := Color("#77deaa")
const LOW := Color("#ed8886")
const MUTED := Color("#939da9")
const LIMIT := 20
var entries: Array
var hovered := -1

static func ink(metric: String, value: String, base: Color) -> Color:
	var number := value.trim_suffix("%").replace(",",".")
	if not number.is_valid_float(): return MUTED
	var n := float(number)
	match metric:
		"K/D": return HIGH if n>=1.15 else LOW if n<0.95 else base
		"WR": return HIGH if n>=60.0 else LOW if n<=40.0 else base
		"RTG": return HIGH if n>=1.20 else LOW if n<0.90 else base
	return base

# A finished match can already be in the history. Align by account and
# pre-match count; never put the latest results on an unrelated snapshot.
static func window(profile: Dictionary, snapshot: Dictionary={}) -> Array:
	var history: Variant=profile.get("history",[])
	if not history is Array or history.is_empty(): return []
	var end: int=history.size()
	if not snapshot.is_empty():
		if str(profile.get("account_id",""))!=str(snapshot.get("account_id","")): return []
		if not profile.has("matches") or not snapshot.has("matches"): return []
		var delta:=int(profile.matches)-int(snapshot.matches)
		if delta<0 or delta>=end: return []
		end-=delta
		var rows: Array=history.slice(maxi(0,end-LIMIT),end)
		return rows if matches_snapshot(rows,profile,snapshot) else []
	return history.slice(maxi(0,end-LIMIT),end)

static func matches_snapshot(rows: Array, profile: Dictionary, snapshot: Dictionary) -> bool:
	if str(profile.get("account_id",""))!=str(snapshot.get("account_id","")): return false
	var sample: Dictionary=snapshot.get("stats",{})
	if rows.size()!=int(sample.get("sample_size",-1)): return false
	var check:=Recent.stats({"history":rows})
	for key in ["count","kills","deaths","winrate"]:
		if not sample.has(key) or not is_equal_approx(float(sample[key]),float(check[key])): return false
	return true

func setup(parent: Control, rows: Array, height: int) -> void:
	name="FaceitFormStrip"
	entries=rows
	custom_minimum_size.y=height
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	mouse_filter=Control.MOUSE_FILTER_PASS
	tooltip_text="Последние 20 матчей · новые справа" if not rows.is_empty() else "Нет данных о последних матчах"
	mouse_exited.connect(_hover.bind(-1))
	parent.add_child(self)

func _hover(index: int) -> void:
	if hovered==index: return
	hovered=index
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hover(clampi(int(event.position.x*LIMIT/maxf(size.x,1.0)),0,LIMIT-1))

func _entry(slot: int) -> Dictionary:
	var index:=slot-LIMIT+entries.size()
	if index<0 or index>=entries.size() or not entries[index] is Dictionary: return {}
	return entries[index]

func _get_tooltip(at: Vector2) -> String:
	var slot:=clampi(int(at.x*LIMIT/maxf(size.x,1.0)),0,LIMIT-1)
	var match_data:=_entry(slot)
	if not match_data.has("won"): return tooltip_text
	var parts:=PackedStringArray(["Победа" if match_data.won else "Поражение"])
	if not str(match_data.get("map","")).is_empty(): parts.append(str(match_data.map).capitalize())
	if match_data.has("kills") and match_data.has("deaths"):
		parts.append("K/D %s/%s"%[match_data.kills,match_data.deaths])
	return "  ·  ".join(parts)+"\n"+tooltip_text

func _draw() -> void:
	var step:=size.x/LIMIT
	var gap:=clampf(step*0.15,1.0,4.0)
	for i in LIMIT:
		var row:=_entry(i)
		var color:=Color("#343940")
		if row.has("won"): color=HIGH if row.won else LOW
		var active:=i==hovered and row.has("won")
		var h:=size.y if active else maxf(3.0,size.y*0.64)
		var rect:=Rect2(roundf(i*step),floorf((size.y-h)*0.5),roundf((i+1)*step)-roundf(i*step)-gap,h)
		draw_rect(rect,Color(color,1.0 if active or i==LIMIT-1 else 0.72))
