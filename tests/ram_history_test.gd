extends SceneTree
# Fixed records, including a late correction. No simulated calendar days.
const Pages=preload("res://scripts/npc_history_pages.gd")
const Attributes=preload("res://scripts/player_attributes.gd")
const Save=preload("res://scripts/save_manager.gd")

func _initialize() -> void:
	_run.call_deferred()

func _archive() -> bool:
	var person:={"id":"npc_ram","skill":44.0,"condition":{"history":[]}}
	var growth:=Attributes.ensure(person,person.id)
	var expected: Array=[]
	var form: Array=[]
	var initial:=PackedByteArray()
	var held: Array=[]
	for i in 200:
		var date:=1+i
		if i%6==0: growth.attributes.aim+=0.000000012345678
		if i%29==0: growth.maps.NUKE+=0.00123456789
		Attributes.record_history(person,date)
		expected.append(growth.history_v1.back())
		var row:={"day":date,"action":"REST","confidence":50.0,"fatigue":0.0,"form":0.1*i}
		if i>=28: row["strain"]=1.0
		person.condition.history.append(row)
		form.append(row)
		if date%8!=0: continue
		Pages.roll_profile(person)
		if date==56:
			assert(Pages.packed(growth) and not Pages.packed(person.condition))
			held=[growth[Pages.FIELD]]
			initial=var_to_bytes(held)
		if date>=56: assert(growth.history_v1.size()>=30 and growth.history_v1.size()<=60)
		assert(growth.history_v1.back().day==date)
	assert(initial==var_to_bytes(held))
	print("RAM_PAGES growth=",growth[Pages.FIELD].map(func(p): return p.day.size())," form=",person.condition[Pages.FIELD].map(func(p): return p.day.size()))
	assert(growth[Pages.FIELD].size()==3 and person.condition[Pages.FIELD].size()==3)
	var plain:=Pages.portable_profile(person)
	for i in expected.size():
		assert(Attributes.history_at(growth,i+1)==Attributes.history_at(plain.development,i+1))
		var actual: Dictionary=plain.development.history_v1[i]
		assert(actual.attributes==expected[i].attributes and actual.maps==expected[i].maps)
		assert(JSON.parse_string(JSON.stringify(actual,"",true,true))==JSON.parse_string(JSON.stringify(expected[i],"",true,true)))
	assert(JSON.parse_string(JSON.stringify(plain.condition.history,"",true,true))==JSON.parse_string(JSON.stringify(form,"",true,true)))
	var wire: Array=JSON.parse_string(Save.Rows.encode(Save.Rows.PLAYERS,person))
	var decoded: Array=[wire]
	assert(Save.Rows.restore(Save.Rows.PLAYERS,decoded))
	var restored: Dictionary=JSON.parse_string(JSON.stringify(plain,"",true,true))
	assert(decoded[0]==restored)
	growth.attributes.aim+=0.5
	Attributes.record_history(person,15)
	assert(Attributes.history_at(growth,15).attributes.aim==growth.attributes.aim)
	assert(Attributes.history_at(growth,16)==Attributes.history_at(plain.development,16))
	assert(initial==var_to_bytes(held))
	print("PASS RAM joined growth, two form schemas, retained pages and late correction")
	return true

func _snapshots() -> bool:
	var save:=Save.new()
	root.add_child(save)
	var a:={"day":1,"event":"a","kind":"COOPERATIVE","extra":[{"known":true}]}
	var b:={"day":2,"event":"b","kind":"HOSTILE"}
	var third:={"day":3,"event":"b","kind":"OTHER"}
	var book:={"days":{"1":a,"2":b.duplicate(),"3":third,"old":[{"version":1}]},"events":{"a":a,"b":b},"last_day":3}
	var local:={"_ranked_reply_baseline":{"first":book,"second":book,"future":[{"x":2}]},"other":[{"text":"тест"}]}
	var c:={"player_name":"Проба","elo":800,"identity_knowledge_v1":{"p":local,"q":local,"legacy":[{"a":1}]}}
	var original:=c.duplicate(true)
	var snapshot:=save._autosave_snapshot(c)
	var large: Dictionary={}
	for i in 259: large["id_%d"%i]=local
	var parallel:=Save._copy_observers(large)
	assert(parallel.keys()==large.keys() and parallel==large)
	assert(not is_same(parallel.id_0._ranked_reply_baseline.first.events.a,parallel.id_258._ranked_reply_baseline.first.events.a))
	var copy: Dictionary=snapshot.identity_knowledge_v1.p._ranked_reply_baseline.first
	assert(snapshot==c and is_same(copy.days["1"],copy.events.a))
	assert(not is_same(copy.events.a,a) and not is_same(copy.events.b,copy.days["2"]))
	assert(not is_same(copy.events.a,snapshot.identity_knowledge_v1.q._ranked_reply_baseline.first.events.a))
	assert(not is_same(copy.events.a,snapshot.identity_knowledge_v1.p._ranked_reply_baseline.second.events.a))
	assert(copy.days["3"]==third and not is_same(copy.days["3"],third))
	var path:="user://ram_writer_%d_%d.json"%[OS.get_process_id(),Time.get_ticks_usec()]
	save.save_path=path
	assert(save.queue_autosave(c))
	a.extra[0].known=false
	b.kind="CHANGED"
	book.days.old[0].version=2
	local._ranked_reply_baseline.future[0].x=0
	local.other.clear()
	c.identity_knowledge_v1.legacy[0].a=0
	assert(snapshot==original)
	for id in parallel:
		assert(parallel[id]==original.identity_knowledge_v1.p)
	assert(await save.flush_queued_saves())
	assert(Save.Codec.read_dictionary(path)==JSON.parse_string(JSON.stringify(original)))
	save.free()
	assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(path))==OK)
	print("PASS RAM isolated autosave, observer and event identity, unknown fields")
	return true

func _run() -> void:
	var ok:=_archive()
	var isolated:=await _snapshots()
	quit(0 if ok and isolated else 1)
