extends RefCounted

# A private, immutable version of one observer's history with one teammate.
# No lookup in the global archive: two observers may remember different facts.
# Each event uses three int32s: event number, day + flags, exact score tuple.
# Event 0 means archive_<day>, -2 means legacy_<day>, -1 is a day only.
const Block=preload("res://scripts/career_numeric_block.gd")
const PREFIX:="faceit_primary_npc_"
const BRANCH:="_ranked_familiar_baseline"
const FIELD:="identity_knowledge_v1"
const TAG:="encounters_v1"
const MAPS:=["MIRAGE","ANCIENT","NUKE","ANUBIS","INFERNO"]
const ROLES:=["RIFLER","ENTRY","SUPPORT","AWP","IGL"]
const COMMON:=["day","map","rating","rating_model_version","role"]
const LIMIT:=1024*1024
const LINK:=1
const NAMED:=2
# Dense observer ledgers otherwise allocate a script instance per peer.
# Retain a single page anchor for verified wire reuse. Short rows fit a
# Variant inline, longer rows use immutable copy-on-write integer buffers.
const DENSE_PEERS:=128

class Diary:
	# All entries for one observer share a single validated buffer. Keep
	# offsets private and slice only when the writer requests one entry.
	var _page: PackedInt32Array
	var _start: int
	# The block is private, read-only and unique to this decoded page.
	var _wire: Array
	func _init(data: PackedInt32Array,start: int=0,wire: Array=[]) -> void:
		_wire=wire
		_page=data
		_start=start

	func append_to(out: PackedInt32Array) -> void:
		out.append_array(_page.slice(_start,_start+_page[_start]))

# Live observations use integers for every number except rating. Loaded
# diaries keep the JSON reader's floats, even after play resumes.
class LiveDiary extends Diary:
	pass

# Only called for new, locally authored books and their replacements. Keep
# hot, long-running partnerships editable to bound the work per settlement.
static func compact_live(book: Dictionary,dense: bool=false) -> Variant:
	if book.events.size()>16: return book
	var words:=PackedInt32Array()
	if not _pack(words,book): return book
	if dense: return _dense(words,0,true)
	return LiveDiary.new(words)

# The live bit uses the sign of the length or complemented last_day.
# Never put this in the file. It preserves integer vs JSON float types.
static func _dense(words: PackedInt32Array,offset: int,live: bool) -> Variant:
	var count:=words[offset]
	if count==5:
		var day:=words[offset+1]
		return Vector4i(~day if live else day,words[offset+2],words[offset+3],words[offset+4])
	var block:=words.slice(offset,offset+count)
	if live: block[0]= -count
	return block

static func live_book(value: Variant) -> bool:
	if value is Vector4i: return value.x<0
	if value is PackedInt32Array: return not value.is_empty() and value[0]<0
	return value is LiveDiary

static func _words(value: Variant) -> PackedInt32Array:
	if value is Vector4i:
		return PackedInt32Array([5,~value.x if value.x<0 else value.x,value.y,value.z,value.w])
	var result: PackedInt32Array=value
	if result[0]<0:
		result=result.duplicate()
		result[0]= -result[0]
	return result

static func _integer(x: Variant,maximum: int) -> bool:
	return (x is int or x is float) and x>=0 and x<=maximum and int(x)==x

# The game has used both division and multiplication for hundredths.
# Only encode an exact match. Every other float uses the existing JSON row.
static func _score(row: Dictionary) -> int:
	if not row.has_all(COMMON) or not _integer(row.rating_model_version,2) or row.rating_model_version!=2 or not (row.rating is int or row.rating is float): return -1
	var rating: float=row.rating
	if not (rating>=0.0 and rating<=5.0): return -1
	var code:=roundi(rating*100.0)
	if rating!=code/100.0:
		if rating!=code*0.01: return -1
		code|=512
	var map:=MAPS.find(row.map)
	var role:=ROLES.find(row.role)
	if map<0 or role<0: return -1
	code|=(map*5+role)<<10
	if row.has("kills"):
		if not _integer(row.kills,126) or not _integer(row.get("headshots"),127): return -1
		return code | (int(row.kills)<<15) | (int(row.headshots)<<22)
	return code | (127<<15)

static func _append(out: PackedInt32Array,row: Variant,key: Variant,days: Dictionary,by_day: bool) -> int:
	if not row is Dictionary or not key is String or not _integer(row.get("day"),536870911) or row.day<1: return -1
	var date:=String.num_int64(int(row.day))
	var named: bool=row.has("event")
	if row.size()!=5+int(named)+2*int(row.has("kills")): return -1
	var score:=_score(row)
	if score<0: return -1
	var id:=-1
	var linked:=false
	if by_day:
		if key!=date or named: return -1
	else:
		if named and row.event!=key: return -1
		if key=="archive_"+date: id=0
		elif key=="legacy_"+date: id= -2
		elif key.length()<=10 and key.is_valid_int() and int(key)>0 and int(key)<=2147483647 and str(int(key))==key: id=int(key)
		else: return -1
		var other: Variant=days.get(date)
		linked=named and other is Dictionary and (is_same(other,row) or other==row)
	out.append(id)
	out.append((int(row.day)<<2) | (NAMED if named else 0) | int(linked))
	out.append(score)
	return int(linked)

# Do not partially encode a diary. Unfamiliar samples, extra metadata and
# divergent projections all retain the literal representation.
static func _pack(out: PackedInt32Array,value: Variant) -> bool:
	if value is Vector4i:
		out.append(5)
		out.append(~value.x if value.x<0 else value.x)
		out.append(value.y)
		out.append(value.z)
		out.append(value.w)
		return true
	if value is PackedInt32Array:
		if value.size()<5 or absi(value[0])!=value.size() or (value.size()-2)%3!=0: return false
		if value[0]>0: out.append_array(value)
		else: out.append_array(_words(value))
		return true
	if value is Diary:
		value.append_to(out)
		return true
	if not value is Dictionary or value.size()!=3 or not _integer(value.get("last_day"),2147483647): return false
	if not value.get("events") is Dictionary or not value.get("days") is Dictionary or value.events.is_empty(): return false
	var start:=out.size()
	out.append(0)
	out.append(int(value.last_day))
	var linked:=0
	var days: Dictionary=value.days
	for key in value.events:
		var result:=_append(out,value.events[key],key,days,false)
		if result<0: return false
		linked+=result
	for date in days:
		var row: Variant=days[date]
		if row is Dictionary and row.has("event"): continue
		if _append(out,row,date,days,true)<0: return false
		linked+=1
	if linked!=days.size(): return false
	out[start]=out.size()-start
	return true

static func encode(ledger: Dictionary,literal: Dictionary,legacy: Callable) -> Variant:
	var words:=PackedInt32Array()
	var names:=PackedStringArray()
	var keys:=ledger.keys()
	keys.sort()
	# Reuse a complete validated page only while the diaries form its exact
	# original sequence. Keep literal rows live. On a replacement, deletion
	# or reordering, copy the contiguous prefix once and resume normal packing.
	var first: Diary
	var anchor: Diary
	var offset:=0
	for uid in keys:
		var entry: Variant=ledger[uid]
		if not uid is String or not uid.begins_with(PREFIX):
			literal[uid]=legacy.call(expand(entry))
			continue
		if entry is Diary:
			if first==null and words.is_empty() and entry._start==0 and not entry._wire.is_empty(): first=entry
			if first!=null and is_same(first._wire,entry._wire) and entry._start==offset:
				names.append(uid.substr(PREFIX.length()))
				offset+=first._page[offset]
				continue
		if first!=null:
			if entry is Vector4i or entry is PackedInt32Array: anchor=first
			words=first._page.slice(0,offset)
			first=null
		var start:=words.size()
		if _pack(words,entry) and words.size()<=LIMIT:
			names.append(uid.substr(PREFIX.length()))
		else:
			words.resize(start)
			literal[uid]=legacy.call(expand(entry))
	if first!=null:
		if offset==first._page.size():
			var ascii: PackedByteArray=first._wire[1]
			return [TAG,names,[first._wire[0],ascii.get_string_from_ascii()],literal]
		words=first._page.slice(0,offset)
	if anchor!=null and words==anchor._page:
		var saved: PackedByteArray=anchor._wire[1]
		return [TAG,names,[anchor._wire[0],saved.get_string_from_ascii()],literal]
	if names.is_empty(): return literal
	return [TAG,names,Block.encode(words.to_byte_array()),literal]

# Validate all offsets, duplicate event/day keys and enum ranges before
# publishing any private data. No length from the file drives allocation.
static func decode(table: Array,materialize: bool,lazy: bool,shared_ids: Dictionary={}) -> Variant:
	if table.size()!=4 or table[0]!=TAG or not table[1] is Array or not table[3] is Dictionary: return null
	var ids: Array=table[1]
	if ids.is_empty(): return null
	var bytes:=Block.decode(table[2])
	if bytes.is_empty() or bytes.size()%4!=0: return null
	var words:=bytes.to_int32_array()
	var wire: Array=[]
	if materialize and lazy:
		# Block.decode already verified canonical base64. Retain one byte
		# per character between saves, without keeping the parsed String.
		wire=[int(table[2][0]),table[2][1].to_ascii_buffer()]
		wire.make_read_only()
	var result: Dictionary={}
	var offset:=0
	var events: Dictionary={}
	var days: Dictionary={}
	for i in ids.size():
		var suffix: Variant=ids[i]
		if not suffix is String or (i>0 and ids[i-1]>=suffix) or offset+5>words.size(): return null
		# The same account appears across hundreds of observers in one block.
		# Share only immutable keys. The bounded pool dies with this read.
		var id: String=shared_ids.get(suffix,"")
		if id.is_empty():
			id=PREFIX+suffix
			if materialize and lazy and shared_ids.size()<4096: shared_ids[suffix]=id
		if table[3].has(id): return null
		var length:=words[offset]
		var end:=offset+length
		if length<5 or end>words.size() or (length-2)%3!=0 or words[offset+1]<0 or words[offset+2]==-1: return null
		events.clear()
		days.clear()
		for j in range(offset+2,end,3):
			var event:=words[j]
			var stamp:=words[j+1]
			var date:=stamp>>2
			var score:=words[j+2]
			if date<=0 or event< -2 or (event==-1 and stamp&3): return null
			if score<0 or score>>29 or (score&511)>500 or ((score>>10)&31)>=25: return null
			if ((score>>15)&127)==127 and score>>22: return null
			if length>5:
				if event!=-1:
					var key:=event if event>0 else -(date*2+int(event==-2))
					if events.has(key): return null
					events[key]=true
				if event==-1 or stamp&LINK:
					if days.has(date): return null
					days[date]=true
			if (stamp&LINK) and not (stamp&NAMED): return null
		if materialize:
			if lazy and i>0 and ids.size()>=DENSE_PEERS:
				result[id]=_dense(words,offset,false)
			else:
				var diary:=Diary.new(words,offset,wire)
				result[id]=diary if lazy else expand(diary)
		offset=end
	return result if offset==words.size() else null

static func expand(value: Variant) -> Variant:
	var start:=0
	var data: PackedInt32Array
	if value is Diary:
		data=value._page
		start=value._start
	elif value is Vector4i or value is PackedInt32Array:
		if value is PackedInt32Array and (value.size()<5 or absi(value[0])!=value.size() or (value.size()-2)%3!=0): return value
		data=_words(value)
	else: return value
	var live:=live_book(value)
	var events: Dictionary={}
	var days: Dictionary={}
	for i in range(start+2,start+data[start],3):
		var id:=data[i]
		var stamp:=data[i+1]
		var day:=stamp>>2
		var key:=str(id) if id>0 else ("legacy_" if id==-2 else "archive_")+str(day)
		var score:=data[i+2]
		var code:=score&511
		var role_map:=(score>>10)&31
		var row: Dictionary={"day":day if live else float(day)}
		if stamp&NAMED: row["event"]=key
		var kills:=(score>>15)&127
		if kills!=127:
			row["headshots"]=(score>>22) if live else float(score>>22)
			row["kills"]=kills if live else float(kills)
		row["map"]=MAPS[floori(role_map/5.0)]
		row["rating"]=code*0.01 if score&512 else code/100.0
		row["rating_model_version"]=2 if live else 2.0
		row["role"]=ROLES[role_map%5]
		if id!=-1: events[key]=row
		if id==-1 or stamp&LINK: days[str(day)]=row
	if not live:
		events.sort()
		days.sort()
	return {"last_day":data[start+1] if live else float(data[start+1]),"events":events,"days":days}

static func portable_local(local: Dictionary) -> Dictionary:
	var ledger: Variant=local.get(BRANCH)
	if not ledger is Dictionary: return local
	var copy:=local
	for uid in ledger:
		var book: Variant=ledger[uid]
		if not (book is Diary or book is Vector4i or book is PackedInt32Array): continue
		if is_same(copy,local):
			copy=local.duplicate()
			copy[BRANCH]=ledger.duplicate()
		copy[BRANCH][uid]=expand(ledger[uid])
	return copy

static func portable(career: Dictionary) -> Dictionary:
	var knowledge: Variant=career.get(FIELD)
	if not knowledge is Dictionary: return career
	var copy:=career
	for id in knowledge:
		if not knowledge[id] is Dictionary: continue
		var local:=portable_local(knowledge[id])
		if is_same(local,knowledge[id]): continue
		if is_same(copy,career):
			copy=career.duplicate()
			copy[FIELD]=knowledge.duplicate()
		copy[FIELD][id]=local
	return copy
