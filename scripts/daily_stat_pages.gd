extends RefCounted

# One inactive NPC date, not the entire book. The live directory still owns
# the date keys and retention, including sparse and late results. No packed
# bytes are ever accepted from a save or sent to the JSON writer.
const MODES:=["cybershoke","aim_hub"]
const HOT_DAYS:=30
const INTERVAL:=16

class Day:
	var _data: PackedByteArray

	func _init(data: PackedByteArray) -> void:
		_data=data

	func read() -> Dictionary:
		return bytes_to_var(_data)

static func read(value: Variant) -> Variant:
	return value.read() if value is Day else value

# Restrict the optimization to the two ordinary scalar/counter shapes.
# Leave extensions, objects, unusual containers and typed imports alone.
static func _ordinary(row: Dictionary) -> bool:
	if row.is_typed() or row.is_empty(): return false
	for field in row:
		if not field is String: return false
		var cell: Variant=row[field]
		if field in ["played","wins","peak","titles","prize"]:
			if not cell is int and not cell is float: return false
			continue
		if not cell is Dictionary or cell.is_typed(): return false
		if field in ["best","arena_best"]:
			for key in cell:
				if not key is String or typeof(cell[key])>TYPE_STRING: return false
		elif field in ["weapons","modes"]:
			for key in cell:
				var values: Variant=cell[key]
				if not key is String or not values is Array or values.is_typed() or values.size()!=(4 if field=="weapons" else 2): return false
				for value in values:
					if not value is int and not value is float: return false
		else: return false
	return true

static func compact_book(book: Variant,today: int) -> void:
	if not book is Dictionary or book.is_read_only() or today<=HOT_DAYS: return
	var days: Variant=book.get("days")
	if not days is Dictionary or days.is_typed(): return
	var updated: Dictionary=days
	for key in days:
		var row: Variant=days[key]
		if not row is Dictionary or not key is String or not key.is_valid_int(): continue
		var stamp:=int(key)
		if stamp<=0 or stamp>today-HOT_DAYS or str(stamp)!=key or not _ordinary(row): continue
		var bytes:=var_to_bytes(row)
		if bytes.is_empty(): continue
		var page:=Day.new(bytes)
		# Preserve numeric types, precision and order. The bytes are produced
		# locally from data-only values, never parsed from an external blob.
		if page.read()!=row: continue
		if is_same(updated,days): updated=days.duplicate()
		updated[key]=page
	if not is_same(updated,days): book["days"]=updated

static func compact_mode(state: Variant) -> void:
	if not state is Dictionary or not state.get("profile_days") is Dictionary: return
	var ledger: Dictionary=state.profile_days
	for id in ledger:
		if not id is String or not id.begins_with("npc_"): continue
		var book: Variant=ledger[id]
		var last: Variant=book.get("last") if book is Dictionary else null
		if (last is int or last is float) and is_finite(float(last)): compact_book(book,int(last))

static func compact_person(career: Dictionary,id: String,day: int) -> void:
	if day<=HOT_DAYS or not id.begins_with("npc_"): return
	for mode in MODES:
		var state: Variant=career.get(mode)
		if state is Dictionary and state.get("profile_days") is Dictionary:
			compact_book(state.profile_days.get(id),day)

# Normally only one player's dates are expanded at a time. Never attach an
# expanded row to a sealed directory or another owner's pending checkpoint.
static func portable_days(days: Dictionary) -> Dictionary:
	var out:=days
	for key in days:
		var row: Variant=days[key]
		if not row is Day: continue
		if is_same(out,days): out=days.duplicate()
		out[key]=row.read()
	return out

static func portable_book(book: Variant) -> Variant:
	if not book is Dictionary or not book.get("days") is Dictionary: return book
	var days:=portable_days(book.days)
	if is_same(days,book.days): return book
	var out: Dictionary=book.duplicate()
	out["days"]=days
	return out

# Only for small/legacy and non-string-key paths that bypass book streaming.
static func portable_ledger(ledger: Dictionary) -> Dictionary:
	var out:=ledger
	for id in ledger:
		var book: Variant=portable_book(ledger[id])
		if is_same(book,ledger[id]): continue
		if is_same(out,ledger): out=ledger.duplicate()
		out[id]=book
	return out

static func portable_mode(state: Dictionary) -> Dictionary:
	if not state.get("profile_days") is Dictionary: return state
	var ledger:=portable_ledger(state.profile_days)
	if is_same(ledger,state.profile_days): return state
	var out:=state.duplicate()
	out["profile_days"]=ledger
	return out

static func portable(career: Dictionary) -> Dictionary:
	var out:=career
	for mode in MODES:
		if not career.get(mode) is Dictionary: continue
		var state:=portable_mode(career[mode])
		if is_same(state,career[mode]): continue
		if is_same(out,career): out=career.duplicate()
		out[mode]=state
	return out
