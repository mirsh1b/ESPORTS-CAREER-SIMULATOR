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
