extends SceneTree
## File-only fixture: pinned reconstruction oracle and real compact checkpoint
## reader, not the calendar, campaign, or a gameplay benchmark.
const Rows = preload("res://scripts/career_row_codec.gd")
const Codec = preload("res://scripts/career_save_codec.gd")
const Stream = preload("res://scripts/career_checkpoint_stream.gd")
const Save = preload("res://scripts/save_manager.gd")
var checks := 0
var cases := 0
var accepted := 0
var rejected := 0
var failures: Array[String] = []

func _check(ok: bool, why: String) -> void:
	checks+=1
	if not ok and failures.size()<16: failures.append(why)

func _initialize() -> void: _run.call_deferred()

# Pinned bc36e227 reconstruction, intentionally not calling new validation.
# Full readers used this even when asked only for name/Elo.
func _legacy_rows(table: Array) -> Array:
	if table.size() not in [2,3] or not table[0] is Array: return []
	var keys: Array=table[0]
	var row: Dictionary={}
	for key in keys:
		if not key is String or row.has(key): return []
		row[key]=null
	if row.is_empty(): return []
	var rows: Array=[]
	if table.size()==2:
		if not table[1] is Array: return []
		for vector in table[1]:
			if not vector is Array or vector.size()!=keys.size(): return []
			var record:=row.duplicate()
			for j in keys.size(): record[keys[j]]=vector[j]
			rows.append(record)
		return rows
	var columns: Variant=table[2]
	if not columns is Array or columns.size()!=keys.size(): return []
	if table[1]==null:
		if not columns[0] is Array: return []
		for i in columns[0].size(): rows.append(row.duplicate())
		for j in keys.size():
			var column: Variant=columns[j]
			if not column is Array or column.size()!=rows.size(): return []
			for i in rows.size(): rows[i][keys[j]]=column[i]
		return rows
	if not keys.has("day"): return []
	var days: Variant=columns[keys.find("day")]
	if not days is Array or typeof(table[1]) not in [TYPE_INT,TYPE_FLOAT] or table[1]<1 or table[1]>days.size() or table[1]!=floorf(table[1]): return []
	var count:=int(table[1])
	for i in count: rows.append(row.duplicate())
	for j in keys.size():
		var changes: Variant=columns[j]
		if not changes is Array or changes.is_empty() or changes.size()%2!=0: return []
		var end:=count
		for i in range(changes.size()-2,-1,-2):
			var start: Variant=changes[i]
			if typeof(start) not in [TYPE_INT,TYPE_FLOAT] or start!=floorf(start) or start<0 or start>=end: return []
			var cell: Variant=changes[i+1]
			for r in range(int(start),end):
				rows[r][keys[j]]=cell.duplicate(true) if r!=int(start) and (cell is Array or cell is Dictionary) else cell
			end=int(start)
		if end!=0: return []
	return rows

func _legacy_players(roster: Variant) -> bool:
	if not roster is Array: return false
	for i: int in roster.size():
		var wire: Variant=roster[i]
		if not wire is Array or wire.size() not in [1,2]: return false
		if wire.size()==2:
			if not wire[0] is Dictionary or not wire[1] is Dictionary: return false
			for path: Array in Rows.DIARIES:
				var key: String=path[1] if path[0]=="" else path[0]+"."+path[1]
				if not wire[1].has(key): continue
				var parent: Variant=wire[0] if path[0]=="" else wire[0].get(path[0])
				if not parent is Dictionary or parent.has(path[1]) or not wire[1][key] is Array: return false
				var rows:=_legacy_rows(wire[1][key])
				if rows.is_empty(): return false
				parent[path[1]]=rows
				wire[1].erase(key)
			if not wire[1].is_empty(): return false
		roster[i]=wire[0]
	return true

func _check_wire(input: Variant, label: String) -> bool:
	cases+=1
	var snapshot := var_to_bytes(input)
	var legacy: Variant=bytes_to_var(snapshot)
	var full: Variant=bytes_to_var(snapshot)
	var expected:=_legacy_players(legacy)
	var actual:=Rows.validate_players(input)
	var restored:=Rows.restore(Rows.PLAYERS,full)
	_check(expected==actual and restored==expected,"same deny/accept for "+label)
	_check(var_to_bytes(input)==snapshot,"metadata verification never mutates the owned wire: "+label)
	if expected:
		accepted+=1
		_check(var_to_bytes(full)==var_to_bytes(legacy),"full restore remains byte-identical including types/order: "+label)
	else: rejected+=1
	return expected

func _example(form: int,count: int,salt: int) -> Array:
	var packed:=[]
	var keys: Array=["day","attributes","maps"]
	for i: int in count:
		packed.append([i+1, {"aim":0.12345678901234567+float(salt)/100.0,"nick":"Ряд 🎮","nested":[i%3]}, ["de_mirage",i%2]])
	if form==0: return [keys,packed]
	var placed: Array=[[],[],[]]
	if form==1:
		for vector: Array in packed:
			for j: int in keys.size(): placed[j].append(vector[j])
		return [keys,null,placed]
	for i: int in count:
		placed[0].append_array([i,packed[i][0]])
	placed[1].append_array([0,packed[0][1]])
	placed[2].append_array([0,packed[0][2],count-1,packed.back()[2]])
	return [keys,count,placed]

func _mutate(table: Array,form: int,mode: int) -> void:
	match mode:
		0: table.clear()
		1: table[0]=77
		2: table[0][1]=table[0][0]
		3: table[0][0]=42
		4: table[0].clear()
		5: table[1]=false
		6: table[1]=2.5
		7: table[1]=[]
		8:
			if form==0: table[1][0].pop_back()
			else: table[2].pop_back()
		9:
			if form==0: table[1][0]="wrong row"
			else: table[2][1]=false
		10:
			if form==0: table[1][0].append(null)
			else: table[2][0].clear()
		11:
			if form==0: table[1].append([])
			else: table[2][2].pop_back()
		12:
			if form==0: table.append("extra")
			else: table[2][1][0]=-1
		13:
			if form==2: table[2][1][0]=1
			elif form==1: table[2][2].pop_back()
			else: table[1][0][1]={"unknown_style":true}
		14:
			if form==2: table[2][0][2]=table[2][0][0]
			elif form==1: table[2][1].append(null)
			else: table[1][0][0]=0.5
		15:
			if form==2: table[2][2][2]=float(table[1])
			elif form==1: table[2][2][0]="opaque future scalar"
			else:table[1][0][2]=null

func _compare_models() -> void:
	for form: int in range(3):
		for source: int in range(20):
			var sample:=_example(form,6+source%11,source)
			var other:=_example(1,7,source+100)
			if source%2==0:
				# Nested base dictionaries with two sibling packed tables.
				_check_wire([[{"id":"npc","adaptive_training":{"setting":1}}, {"adaptive_training.matches":sample,"adaptive_training.recent_matches":other}]],"valid nested %d/%d"%[form,source])
			else:
				_check_wire([[{"id":"npc"}, {"history":sample}]],"valid root %d/%d"%[form,source])
			for mode: int in range(16):
				var mutated:=sample.duplicate(true)
				_mutate(mutated,form,mode)
				_check_wire([[{"id":"npc"},{"history":mutated}]],"mutation %d/%d/%d"%[form,source,mode])
	for shape: Variant in [false,{},[],[null],[[]],[[null]], [[null,{}]], [[{},false]], [[{"history":[]},{"history":_example(0,6,0)}]], [[{}, {"unknown.future":_example(1,6,0)}]], [[{}, {"development.history_v1":_example(2,6,0)}]], [[{"development":[]}, {"development.history_v1":_example(2,6,0)}]], [[{"development":{"history_v1":[]}}, {"development.history_v1":_example(2,6,0)}]], [[123],[false],[{"unknown":true}]]]:
		_check_wire(shape,"fixed unusual or legacy literal")
	# Repeated cells remain independent mutable objects even if an identity
	# read preceded full restoration and the compact cells were identical.
	var rows: Array=[[{}, {"history":_example(2,33,1)}]]
	_check(Rows.validate_players(rows) and Rows.restore(Rows.PLAYERS,rows),"valid repeated cells pass both routes")
	rows[0].history[1].attributes.nested.append(99)
	_check(not rows[0].history[2].attributes.nested.has(99) and not rows[0].history[0].attributes.nested.has(99),"full rehydration keeps every repeated nested row independently editable")

func _exact_table_file(path: String, wires: Array) -> String:
	var segments: Array[String]=["{","\"elo\":650",",\t\"faceit_players\":"+JSON.stringify(wires,"",true,true),",\t\"identity_knowledge_v1\":{}",",\t\"player_name\":\"Тест 🎮\"","}"]
	var total:=0
	var payloads: Array[PackedByteArray]=[]
	var context:=HashingContext.new()
	if not Codec.start_digest(context,true): return ""
	for text: String in segments:
		var raw:=text.to_utf8_buffer()
		if context.update(raw)!=OK: return ""
		total+=raw.size();payloads.append(raw)
	var digest:=context.finish().hex_encode()
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null: return ""
	file.store_buffer(Codec.TABLE_MAGIC.to_ascii_buffer());file.store_64(total);file.store_buffer(digest.to_ascii_buffer())
	for raw: PackedByteArray in payloads:
		file.store_32(raw.size());file.store_32(0);file.store_buffer(raw)
	file.flush()
	var ok:=file.get_error()==OK
	file.close()
	return digest if ok else ""

func _real_readers() -> void:
	var path: String="user://metadata-only-%d.nrz"%Time.get_ticks_usec()
	var path2:=path+".portable"
	var manager:=Save.new()
	root.add_child(manager)
	for valid: bool in [true,false]:
		var table:=_example(2,22,0)
		if not valid: table[2][1][0]=1 # Non-zero first run; header and digest still match.
		var wires: Array=[[{}, {"history":table}]]
		var digest:=_exact_table_file(path,wires)
		_check(not digest.is_empty() and Codec.verify_digest(path,digest),"control: actual UTF-8 bytes and SHA of the fixture are valid")
		var before:=FileAccess.get_sha256(path)
		var preview:=Codec.read_dictionary(path,true)
		var full:=Codec.read_dictionary(path)
		_check(manager._checkpoint_readable(path)==valid,"actual backup/recovery validator agrees with baseline acceptance")
		if valid:
			# File JSON restores numbers as Float, unlike the authored Int literals.
			var expected_identity: Dictionary=JSON.parse_string('{"player_name":"Тест 🎮","elo":650}')
			var expected_rows: Array=_legacy_rows(JSON.parse_string(JSON.stringify(table,"",true,true)))
			_check(preview==expected_identity,"hand-framed reader returns only the exact persisted identity")
			_check(full.get("faceit_players",[])==[{"history":expected_rows}],"hand-framed reader rehydrates the full exact history")
		else:
			_check(preview.is_empty() and full.is_empty(),"malformed compact body with correct physical/logical checksums is denied by both routes")
		_check(before==FileAccess.get_sha256(path),"validating never rewrites the selected source or staging file")
	# A normal writer emits all three table forms, then old/full expected JSON.
	var career: Dictionary={"player_name":"Полный 🎮","elo":760,"faceit_players":[],"identity_knowledge_v1":{}}
	for i: int in 132:
		var history: Array=[]
		var evolution: Array=[]
		for j: int in (8 if i%2==0 else 21):
			history.append({"day":j,"note":"Карта + эло","score":2.12345678901234})
			evolution.append({"day":j,"attributes":{"aim":55.5,"unknown":[1,2,"Ж"]},"maps":{"de_mirage":3}})
		career.faceit_players.append({"id":"npc_%d"%i,"history":history,"development":{"history_v1":evolution},"unknown":1.12345678901234567})
		career.identity_knowledge_v1["observer_%d"%i]={"events":[],"unknown":{"visible":"only actual facts"}}
	var result:=Stream.new().write_checkpoint(path2,career)
	_check(not result.is_empty() and Codec.verify_digest(path2,str(result.get("digest",""))),"ordinary real NRZ3 writer and independent verification preserved")
	var preview:=Codec.read_dictionary(path2,true)
	var full:=Codec.read_dictionary(path2)
	var expected_full: Dictionary=JSON.parse_string(JSON.stringify(career,"",true,true))
	_check(preview=={"player_name":expected_full.player_name,"elo":expected_full.elo},"actual writer restores only exact persisted Unicode/name and numeric identity")
	_check(full==expected_full,"actual writer's exact Unicode, floats, baseline and 132 rosters restore")
	for name: String in [path,path2]: DirAccess.remove_absolute(ProjectSettings.globalize_path(name))
	manager.free()

func _run() -> void:
	_compare_models()
	_real_readers()
	_check(cases>=1000 and accepted>100 and rejected>500,"corpus covers valid and invalid forms")
	for problem: String in failures: push_error(problem)
	if failures.is_empty(): print("CAREER IDENTITY PROJECTION PASS: %d checks over %d pinned-oracle shapes (%d valid/%d denied), exact NRZ3 identity/full restore, deep independence and unchanged bytes."%[checks,cases,accepted,rejected])
	quit(int(not failures.is_empty()))
