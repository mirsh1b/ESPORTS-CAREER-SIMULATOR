extends RefCounted

## A recorded clock and the archive serial define the same order in the save
## and in HLTV. Legacy rows have a day but no invented completion time.
static func end_stamp(m:Dictionary)->int:
	var raw:Variant=m.get("ended_at",-1)
	if not (raw is int or raw is float) or not is_finite(float(raw)) or float(raw)!=floorf(float(raw)):return -1
	return int(raw) if int(raw)>=0 else -1

static func end_day(m:Dictionary)->int:
	var at:=end_stamp(m)
	return floori(float(at)/1440.0)+1 if at>=0 else int(m.day)

static func latest_first(a:Dictionary,b:Dictionary)->bool:
	var sa:=end_stamp(a)
	var sb:=end_stamp(b)
	# Keep legacy maps in archive order on their day; only compare recorded times.
	if sa>=0 and sb>=0 and sa!=sb:return sa>sb
	if sa<0 or sb<0:
		var da:=end_day(a)
		var db:=end_day(b)
		if da!=db:return da>db
		if sa!=sb:return sa>sb
	return int(a.id)>int(b.id)

# This is only a choice of sorting algorithm, never a limit on the archive.
# Pack exact (recorded day, minute/legacy marker, serial, source position)
# into an unsigned-in-practice 63 bit key. Outliers and ties run the original
# comparator, which also preserves its behavior for ambiguous old input.
const VIEW_INDEX_BITS := 13
const VIEW_INDEX_MASK := (1 << VIEW_INDEX_BITS)-1
const VIEW_ID_BITS := 24
const VIEW_MINUTE_BITS := 11
const VIEW_DAY_LIMIT := 1 << 15

static func sort_latest(maps: Array) -> void:
	var size := maps.size()
	if size<48 or size>VIEW_INDEX_MASK+1:
		maps.sort_custom(latest_first)
		return
	var keys := PackedInt64Array()
	if keys.resize(size)!=OK:
		maps.sort_custom(latest_first)
		return
	var previous := -1
	var newest_first := true
	var oldest_first := true
	for i in size:
		var m: Dictionary=maps[i]
		var at:=end_stamp(m)
		var serial:=int(m.id)
		if at>=(VIEW_DAY_LIMIT-1)*1440 or serial<1 or serial>=(1 << VIEW_ID_BITS):
			maps.sort_custom(latest_first)
			return
		var day:=floori(float(at)/1440.0)+1 if at>=0 else int(m.day)
		if day<1 or day>=VIEW_DAY_LIMIT:
			maps.sort_custom(latest_first)
			return
		# Legacy maps follow all clocked maps of the same day. Using this
		# bounded stamp interval keeps the day calculation exact.
		var minute:=at%1440+1 if at>=0 else 0
		var key:=(((day << VIEW_MINUTE_BITS) | minute) << VIEW_ID_BITS) | serial
		if i>0:
			if key==previous:
				maps.sort_custom(latest_first)
				return
			if key<previous: oldest_first=false
			else: newest_first=false
		previous=key
		keys[i]=(key << VIEW_INDEX_BITS) | i
	if newest_first: return
	if oldest_first:
		maps.reverse()
		return
	keys.sort()
	# Nonadjacent duplicate keys also need the exact original path. Check
	# them before replacing any positions in the source array.
	for i in range(1,size):
		if (keys[i] >> VIEW_INDEX_BITS)==(keys[i-1] >> VIEW_INDEX_BITS):
			maps.sort_custom(latest_first)
			return
	var source:=maps.duplicate()
	for i in size:
		maps[i]=source[keys[size-1-i] & VIEW_INDEX_MASK]
