extends SceneTree
## Exact old NRZ3 observer reconstruction vs read-only metadata validation.
const Rows = preload("res://scripts/career_row_codec.gd")
const Codec = preload("res://scripts/career_save_codec.gd")
const Stream = preload("res://scripts/career_checkpoint_stream.gd")
const FULL: Array=["day","event","headshots","kills","map","rating","rating_model_version","role"]
const SHORT: Array=["day","event","map","rating","rating_model_version","role"]
const REPLY: Array=["day","event","kind"]
const SCHEMAS: Array=[
	FULL,SHORT,REPLY,
	["day","headshots","kills","map","rating","rating_model_version","role"],
	["day","map","rating","rating_model_version","role"]
]
const LEDGERS: Array=["_ranked_familiar_baseline","_ranked_reply_baseline"]
var failures: Array[String]=[]
var checks: int=0
var valid: int=0
var denied: int=0

func _initialize() -> void: _run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks+=1
	if not ok and failures.size()<32: failures.append(label)

# Pinned bc36e227 validation through a full throwaway reconstruction.
func _old_expand(rows: Dictionary,events: Variant=null) -> bool:
	for id in rows:
		var sample: Variant=rows[id]
		if sample is String and events is Dictionary:
			if not events.has(sample) or not events[sample] is Dictionary or events[sample].get("event")!=sample: return false
			rows[id]=events[sample]
			continue
		if not sample is Array or sample.is_empty(): return false
		if sample.size()==1:
			rows[id]=sample[0]
			continue
		var index: Variant=sample[0]
		if typeof(index) not in [TYPE_INT,TYPE_FLOAT] or index<0 or index>=SCHEMAS.size() or index!=floorf(index): return false
		var keys: Array=SCHEMAS[int(index)]
		if sample.size()!=keys.size()+1: return false
		var record: Dictionary={}
		for i in keys.size(): record[keys[i]]=sample[i+1]
		rows[id]=record
	return true

func _old_memory(base: Dictionary,tables: Dictionary) -> bool:
	for branch in tables:
		var ledger: Variant=tables[branch]
		if branch not in LEDGERS or base.has(branch) or not ledger is Dictionary: return false
		for uid in ledger:
			var entry: Variant=ledger[uid]
			if not entry is Array: return false
			if entry.size()==1:
				ledger[uid]=entry[0]
				continue
			if entry.size()!=3 or not entry[1] is Dictionary or not entry[2] is Dictionary: return false
			if not _old_expand(entry[1]) or not _old_expand(entry[2],entry[1]): return false
			ledger[uid]={"last_day":entry[0],"events":entry[1],"days":entry[2]}
		base[branch]=ledger
	return true

func _old_observers(rows: Variant) -> bool:
	if not rows is Dictionary: return false
	for id in rows.keys():
		var wire: Variant=rows[id]
		if not wire is Array or wire.size() not in [1,2]: return false
		if wire.size()==2:
			if not wire[0] is Dictionary or not wire[1] is Dictionary or not _old_memory(wire[0],wire[1]): return false
		rows[id]=wire[0]
	return true

func _same(rows: Variant, label: String) -> void:
	var before: PackedByteArray=var_to_bytes(rows)
	var expected: Variant=bytes_to_var(before)
	var actual: Variant=bytes_to_var(before)
	var passes: bool=_old_observers(expected)
	_check(Rows.validate_observers(rows)==passes and Rows.restore(Rows.KNOWLEDGE,actual)==passes,label+": strict loader/metadata/old agreement")
	_check(var_to_bytes(rows)==before,label+": metadata does not write into the original wire")
	if passes:
		valid+=1
		_check(var_to_bytes(expected)==var_to_bytes(actual),label+": full restore exact (types and field order)")
	else:
		denied+=1

func _tuple(schema: int,event_id: Variant) -> Array:
	var value: Array=[float(schema)]
	for key: String in SCHEMAS[schema]:
		match key:
			"day": value.append(1201)
			"event": value.append(event_id)
			"rating": value.append(1.12345678901234567)
			"kind": value.append("Результат 🎮")
			_: value.append({"unknown":[true,24,"Ж"]})
	return value

func _check_shapes() -> void:
	for schema: int in range(SCHEMAS.size()):
		for seed: int in range(24):
			var event_id: String="" if seed==0 else "матч:%d 🎮"%seed
			var event: Array=_tuple(schema,event_id)
			for mutation: int in range(13):
				var events: Dictionary={event_id:event.duplicate(true)}
				var days: Dictionary={"1200":event_id,"1201":_tuple((schema+1)%SCHEMAS.size(),event_id)}
				match mutation:
					1: days["1200"]="missing"
					2: days["1200"]=null
					3: events[event_id]=[{"event":event_id,"other":{"mutable":true}}]
					4: events[event_id]=[{"event":"wrong"}]
					5: events[event_id]=[[event_id]]
					6: events[event_id]=event_id
					7: events[event_id].append(null)
					8: events[event_id][0]=float(schema)+0.25
					9: events[event_id][0]=true
					10: events[event_id][0]=-1
					11: days["1201"]=[{"event":event_id,"nested":"literal"}]
					12:
						events["literal"]=[{"event":"literal"}]
						days["1200"]="literal"
				_same({"known":[{"note":"metadata"}, {LEDGERS[seed%2]:{"uid":[1201,events,days],"literal":[{"future":true}]}}],"old":[false]},"%d/%d/%d"%[schema,seed,mutation])
	for rows: Variant in [false,[],{},{"nil":null},{"nil":[]},{"nil":[null]},{"nil":[null,{}]},{"m":[{},false]},{"m":[{},{"unknown":{}}]},{"m":[{LEDGERS[0]:{}},{LEDGERS[0]:{}}]},{"m":[{},{LEDGERS[0]:false}]},{"m":[{},{LEDGERS[0]:{"id":[]}}]},{"m":[{},{LEDGERS[0]:{"id":[1,[],{}]}}]},{"m":[{},{LEDGERS[0]:{"id":[1,{},[]]}}]}, {12:[{"future":true},{}]}]:
		_same(rows,"legacy literal or malformed branch")
	var observer: Dictionary={"observer":[{},{LEDGERS[0]:{"uid":[1201,{"r":_tuple(0,"r"),"q":[{"event":"q"}]},{"1201":"r","1200":"r","1199":"q"}]}}]}
	_check(Rows.validate_observers(observer) and Rows.restore(Rows.KNOWLEDGE,observer),"legal compressed and literal day links")
	var ledger: Dictionary=observer.observer[LEDGERS[0]].uid
	_check(is_same(ledger.events.r,ledger.days["1201"]) and is_same(ledger.days["1201"],ledger.days["1200"]),"full reader retains intentional event/day identity")
	_check(is_same(ledger.events.q,ledger.days["1199"]) and not is_same(ledger.events.q,ledger.events.r),"literal day links still reference only the chosen event")

func _wire_file(path: String, wire: Dictionary) -> String:
	# Both compact table fields are mandatory in NRZ3. Keeping an empty
	# valid roster distinguishes observer denial from a broken outer schema.
	var chunks: Array[String]=["{","\"elo\":850",",\t\"faceit_players\":[]",",\t\"identity_knowledge_v1\":"+JSON.stringify(wire,"",true,true),",\t\"player_name\":\"Точный 🎮\"","}"]
	var data: Array[PackedByteArray]=[]
	var sha:=HashingContext.new()
	if not Codec.start_digest(sha,true): return ""
	var total: int=0
	for chunk: String in chunks:
		var bytes: PackedByteArray=chunk.to_utf8_buffer()
		if sha.update(bytes)!=OK: return ""
		total+=bytes.size()
		data.append(bytes)
	var digest: String=sha.finish().hex_encode()
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null: return ""
	file.store_buffer(Codec.TABLE_MAGIC.to_ascii_buffer())
	file.store_64(total)
	file.store_buffer(digest.to_ascii_buffer())
	for bytes: PackedByteArray in data:
		file.store_32(bytes.size())
		file.store_32(0)
		file.store_buffer(bytes)
	file.flush()
	var ok: bool=file.get_error()==OK
	file.close()
	return digest if ok else ""

func _native_files() -> void:
	var path: String="user://observer-identity-%d.nrz3"%Time.get_ticks_usec()
	var expected_meta: Dictionary=JSON.parse_string('{"player_name":"Точный 🎮","elo":850}')
	for kind: int in range(6):
		var events: Dictionary={"id":_tuple(0,"id")}
		var days: Dictionary={"1201":"id"}
		match kind:
			1: events.id[2]="wrong"
			2: events.id=_tuple(3,"unused")
			3: events.id=[{"event":"other"}]
			4: days["1201"]=[0,5]
			5: days["1201"]="missing"
		var wire: Dictionary={"key":[{},{LEDGERS[0]:{"uid":[1201,events,days]}}]}
		var digest: String=_wire_file(path,wire)
		_check(not digest.is_empty() and Codec.verify_digest(path,digest),"header and checksums remain valid for shape %d"%kind)
		var before: String=FileAccess.get_sha256(path)
		var meta: Dictionary=Codec.read_dictionary(path,true)
		var full: Dictionary=Codec.read_dictionary(path)
		if kind==0:
			var expected: Dictionary=JSON.parse_string(JSON.stringify(wire,"",true,true))
			_check(_old_observers(expected),"old native fixture control")
			_check(meta==expected_meta,"valid manual NRZ3 exact identity projection")
			_check(full.get("identity_knowledge_v1")==expected and full.get("faceit_players")==[],"valid manual NRZ3 complete observer and roster restore")
		else:
			_check(meta.is_empty() and full.is_empty(),"both native routes deny semantically invalid shape %d with valid checksums"%kind)
		_check(FileAccess.get_sha256(path)==before,"read-only native route keeps exact file bytes")
	var portable: String=path+".portable"
	var c: Dictionary={"player_name":"Точный 🎮","elo":850,"faceit_players":[],"identity_knowledge_v1":{}}
	for i: int in range(140):
		var stamp: Dictionary={"day":1201,"event":"матч","map":"de_mirage","rating":1.12345678901234567,"rating_model_version":4,"role":"entry"}
		var memo: String="Старый матч 🎮\n".repeat(300)
		c.faceit_players.append({"id":"npc_%d"%i})
		c.identity_knowledge_v1["observer_%d"%i]={LEDGERS[i%2]:{"uid":{"last_day":1201,"events":{"матч":stamp},"days":{"1201":stamp,"1200":{"event":"other","memo":memo}}}}}
	var result: Dictionary=Stream.new().write_checkpoint(portable,c)
	var frames: Array=result.get("sections",{}).get(Rows.KNOWLEDGE,{}).get("frames",[])
	_check(frames.size()>1 and Codec.verify_digest(portable,str(result.get("digest",""))),"ordinary native writer crosses multiple observer frames with original compact encoding")
	var before: String=FileAccess.get_sha256(portable)
	_check(Codec.read_dictionary(portable,true)==expected_meta,"native metadata read of multi-frame Unicode roster")
	_check(Codec.read_dictionary(portable)==JSON.parse_string(JSON.stringify(c,"",true,true)),"native full read matches the complete original seeded roster and observer history")
	_check(FileAccess.get_sha256(portable)==before,"multi-frame projection never rewrites storage")
	for file: String in [path,portable]: DirAccess.remove_absolute(ProjectSettings.globalize_path(file))

func _run() -> void:
	_check_shapes()
	_native_files()
	_check(valid>300 and denied>900,"both accepted and denied shapes meaningfully covered")
	for problem: String in failures: push_error(problem)
	if failures.is_empty(): print("OBSERVER PROJECTION PASS: %d exact checks, %d accepted/%d denied shapes; complete native compact restore and metadata-only parity."%[checks,valid,denied])
	quit(int(not failures.is_empty()))
