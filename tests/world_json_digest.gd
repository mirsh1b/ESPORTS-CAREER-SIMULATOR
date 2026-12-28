extends RefCounted
const DailyPages=preload("res://scripts/daily_stat_pages.gd")
const Encounters=preload("res://scripts/career_encounter_pages.gd")

# Preserve full-precision JSON of the portable world byte for byte. Split only
# the outer containers of a settled world, never mutate or copy its contents.
static func calculate(world: Dictionary) -> String:
	var context:=HashingContext.new()
	if context.start(HashingContext.HASH_SHA256)!=OK: return ""
	if not _write(context,world,3): return ""
	return context.finish().hex_encode()

# Dot assignment can introduce StringName keys at the root. Let the original
# serializer sort those mixed key types using just their small slot numbers.
static func _ordered_keys(value: Dictionary) -> Array:
	var keys:=value.keys()
	var named:=false
	for key in keys:
		if key is StringName: named=true
		elif not key is String: return []
	if not named:
		keys.sort()
		return keys
	var slots: Dictionary={}
	for i in keys.size(): slots[keys[i]]=i
	var names: Variant=JSON.parse_string(JSON.stringify(slots,"",true,true))
	if not names is Dictionary or names.size()!=keys.size(): return []
	var ordered: Array=[]
	for name in names:
		var key: Variant=keys[int(names[name])]
		if str(key)!=name: return []
		ordered.append(key)
	return ordered

static func _write(context: HashingContext,value: Variant,depth: int,observers: bool=false,daily: bool=false) -> bool:
	if depth>0 and value is Array:
		if context.update("[".to_utf8_buffer())!=OK: return false
		for i in value.size():
			if i>0 and context.update(",".to_utf8_buffer())!=OK: return false
			# One complete player, room or historical map at a time.
			if context.update(JSON.stringify(value[i],"",true,true).to_utf8_buffer())!=OK: return false
		return context.update("]".to_utf8_buffer())==OK
	if depth>0 and value is Dictionary:
		var keys:=_ordered_keys(value)
		if keys.size()!=value.size():
			return context.update(JSON.stringify(value,"",true,true).to_utf8_buffer())==OK
		if context.update("{".to_utf8_buffer())!=OK: return false
		for i in keys.size():
			var key: Variant=keys[i]
			var prefix:=("" if i==0 else ",")+JSON.stringify(str(key),"",true,true)+":"
			if context.update(prefix.to_utf8_buffer())!=OK: return false
			# Hash facts, never process-specific object IDs. Expand only one
			# observer at a time, outside the measured simulation interval.
			var child: Variant=value[key]
			if observers and child is Dictionary: child=Encounters.portable_local(child)
			if daily: child=DailyPages.portable_book(child)
			if not _write(context,child,depth-1,depth==3 and key==Encounters.FIELD,depth==2 and key=="profile_days"): return false
		return context.update("}".to_utf8_buffer())==OK
	return context.update(JSON.stringify(value,"",true,true).to_utf8_buffer())==OK
