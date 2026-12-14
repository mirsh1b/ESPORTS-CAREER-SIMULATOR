extends RefCounted

# Read-only projection of the retained rivalry records. No entries are added
# to the save, and no display-only correction can affect the underlying score.
const DuelStats = preload("res://scripts/dm_duel_stats.gd")
const LevelBadge = preload("res://scripts/faceit_level_badge.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const PAGE := 60
const MINI := 22
static var _small_icons: Dictionary = {}

static func _count(value: Variant) -> int:
	if value is int: return value if value>=0 else -1
	if value is float and is_finite(value) and value>=0 and value==floorf(value): return int(value)
	return -1

static func pair(value: Variant) -> Array:
	if not value is Array or value.size()<2: return []
	var k := _count(value[0])
	var d := _count(value[1])
	return [k,d] if k>=0 and d>=0 else []

static func analysis(raw: Dictionary) -> Dictionary:
	var out := {}
	for key in DuelStats.GROUPS:
		var row := pair(raw.get(key))
		if not row.is_empty(): out[key]=row
	var full := pair(raw.get("ALL"))
	if not full.is_empty(): out["ALL"]=full
	return out

static func _history(rows: Variant,day: int) -> Array:
	var result := []
	if not rows is Array: return result
	for sample in rows:
		if not sample is Array or sample.size()<3: continue
		var score := pair(sample)
		var stamp := _count(sample[2])
		if stamp<1 or stamp>day or score.is_empty() or int(score[0])+int(score[1])<DuelStats.MIN_DUELS: continue
		result.append([score[0],score[1],stamp])
	return result

# Only compact rank art is shared. Each rank follows its actual source texture.
# Never capture account data here, and never read GPU pixels in a text callback.
static func _miniature(elo: int) -> Texture2D:
	if elo<=0: return null
	var rank := LevelBadge.level(elo)
	var source := LevelBadge.texture(elo)
	if source==null: return null
	var prior: Dictionary=_small_icons.get(rank,{})
	if is_same(prior.get("source"),source): return prior.get("small") as Texture2D
	var pixels := source.get_image()
	var small: Texture2D
	if pixels!=null and not pixels.is_empty():
		if pixels.is_compressed(): pixels.decompress()
		if not pixels.is_compressed():
			if pixels.has_mipmaps(): pixels.clear_mipmaps()
			pixels.resize(MINI,MINI,Image.INTERPOLATE_LANCZOS)
			small=ImageTexture.create_from_image(pixels)
	_small_icons[rank]={"source":source,"small":small}
	return small

static func prepare(c: Dictionary,raw: Variant) -> Dictionary:
	var out := {}
	if not raw is Dictionary: return out
	var day := int(c.get("day",1))
	var generations: Variant=c.get("npc_generations")
	var retired: Variant=generations.get("retired") if generations is Dictionary else null
	for raw_id in raw:
		if not raw_id is String: continue
		var id := str(raw_id)
		if id.is_empty() or id=="you" or id.begins_with("npc_alt_") or id.begins_with("alt_"): continue
		var record: Variant=raw[id]
		if not record is Dictionary: continue
		var meetings := _count(record.get("meetings"))
		if meetings<2: continue
		var k := _count(record.get("k"))
		var d := _count(record.get("d"))
		if k<0 or d<0 or k+d==0: continue
		var name := str(record.get("name","")).strip_edges() if record.get("name") is String else ""
		if name.is_empty() or name==id: name="Ник не сохранился"
		var last := _count(record.get("last_day"))
		if last<1 or last>day: last=0
		# Known archived IDs do not need failed lookups across the entire roster.
		var archived: bool=retired is Dictionary and retired.get(id) is Dictionary
		var person: Dictionary=retired[id] if archived else Rules.contact_profile(c,id)
		if bool(person.get("is_alias",false)): continue
		var available := not archived and not person.is_empty() and not person.has("retired_day") and not bool(person.get("retired",false))
		var elo := maxi(0,_count(person.get("elo"))) if available and not bool(person.get("faceit_no_account",false)) else 0
		var caption := "%s · %d дуэлей · %d встреч"%[name,k+d,meetings]
		if elo>0: caption+=" · %d ELO"%elo
		out[id]={"k":k,"d":d,"meetings":meetings,"last_day":last,"name":name,"key":name.to_lower(),
			"early":_history(record.get("early"),day),"recent":_history(record.get("recent"),day),
			"elo":elo,"icon":_miniature(elo),"caption":caption,
			"account":str(person.get("faceit_account_uid","")),"available":not person.is_empty(),"archived":archived}
	return out

static func sorted_ids(rivals: Dictionary,sort_mode: int) -> Array:
	var ordered_ids := rivals.keys()
	ordered_ids.sort_custom(func(a,b):
		var left: Dictionary=rivals[a]
		var right: Dictionary=rivals[b]
		var left_duels := int(left.get("k",0))+int(left.get("d",0))
		var right_duels := int(right.get("k",0))+int(right.get("d",0))
		var left_meetings := int(left.get("meetings",0))
		var right_meetings := int(right.get("meetings",0))
		var left_day := int(left.get("last_day",0))
		var right_day := int(right.get("last_day",0))
		if sort_mode==0:
			if left_duels!=right_duels: return left_duels>right_duels
			if left_meetings!=right_meetings: return left_meetings>right_meetings
		elif sort_mode==1:
			if left_meetings!=right_meetings: return left_meetings>right_meetings
			if left_duels!=right_duels: return left_duels>right_duels
		elif sort_mode==2:
			if left_day!=right_day: return left_day>right_day
			if left_duels!=right_duels: return left_duels>right_duels
		else:
			var left_name := str(left.get("name",a)).to_lower()
			var right_name := str(right.get("name",b)).to_lower()
			if left_name!=right_name: return left_name<right_name
			if left_duels!=right_duels: return left_duels>right_duels
		if left_day!=right_day: return left_day>right_day
		return str(a)<str(b))
	return ordered_ids

static func search(ordered_ids: Array,rivals: Dictionary,query: String) -> Array:
	var needle := query.strip_edges().to_lower()
	if needle.is_empty(): return ordered_ids
	var matches := []
	for id in ordered_ids:
		if str(rivals[id]["key"]).contains(needle): matches.append(id)
	return matches
