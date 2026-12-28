extends SceneTree
# Fixed observer records, no matches or calendar ticks. Run unchanged on
# both revisions in fresh debug processes with SAVE_BENCH_PHASE set.
const Memory=preload("res://scripts/identity_encounter_memory.gd")
const Pages=preload("res://scripts/career_encounter_pages.gd")
const Save=preload("res://scripts/save_manager.gd")
const Rows=preload("res://scripts/career_row_codec.gd")
const Digest=preload("res://tests/world_json_digest.gd")
const OBSERVERS:=256
const PEERS:=96

func _initialize() -> void:
	_run.call_deferred()

func _measure(stage: String,start: int) -> void:
	print("RAM_ENCOUNTERS ",JSON.stringify({"phase":OS.get_environment("SAVE_BENCH_PHASE"),
		"stage":stage,"observers":OBSERVERS,"peers":PEERS,"elapsed_us":Time.get_ticks_usec()-start,
		"memory_bytes":OS.get_static_memory_usage(),"peak_bytes":OS.get_static_memory_peak_usage()}))

func _view(first: int) -> Dictionary:
	var accounts: Dictionary={}
	for i in range(first,first+4):
		accounts[Pages.PREFIX+str(i)]={"team":0,"role":"AWP","rating":(95+i%35)*0.01,
			"rating_model_version":2,"kills":20,"headshots":i%17}
	return {"accounts":accounts,"own_team":0,"map":"NUKE"}

func _run() -> void:
	var people: Dictionary={}
	var world:={Pages.FIELD:people}
	var start:=Time.get_ticks_usec()
	_measure("start",start)
	for i in OBSERVERS:
		var id:="npc_%04d"%(1000+i)
		var local: Dictionary={}
		for j in range(0,PEERS,4):
			Memory._compare_encounters({},id,str(1+i*PEERS+j),[],8,{},local,_view(j),{})
		people[id]=local
		if (i+1)%64==0: _measure(str(i+1),start)
	start=Time.get_ticks_usec()
	var snapshot:=Save._copy_observers(people)
	_measure("snapshot",start)
	var digest:=Digest.calculate(world)
	assert(digest==Digest.calculate({Pages.FIELD:snapshot}))
	var compact:=0
	var restored: Dictionary={}
	for id in snapshot:
		for book in snapshot[id][Pages.BRANCH].values():
			if book is Pages.Diary: compact+=1
		var text:=Rows.encode(Rows.KNOWLEDGE,snapshot[id])
		restored[id]=JSON.parse_string(text)
		Memory._compare_encounters({},id,"100000",[],9,{},people[id],_view(0),{})
		assert(Rows.encode(Rows.KNOWLEDGE,snapshot[id])==text)
		assert(Rows.encode(Rows.KNOWLEDGE,people[id])!=text)
	people.clear()
	start=Time.get_ticks_usec()
	assert(Rows.restore(Rows.KNOWLEDGE,restored,true,true))
	_measure("restored",start)
	for id in snapshot:
		# Decoded integer fields are floats. Preserve the exact binary rating
		# from the compact block instead of rounding it through decimal JSON.
		var expected:=Pages.portable_local(snapshot[id]).duplicate(true)
		for book in expected[Pages.BRANCH].values():
			book.last_day=float(book.last_day)
			for index in [book.events,book.days]:
				for row in index.values():
					for key in ["day","rating_model_version","kills","headshots"]: row[key]=float(row[key])
		assert(Pages.portable_local(restored[id])==expected)
	print("RAM_ENCOUNTERS packed=",compact," digest=",digest)
	print("PASS RAM_ENCOUNTERS")
	quit()
