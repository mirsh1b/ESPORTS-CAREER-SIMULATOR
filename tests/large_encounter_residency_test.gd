extends SceneTree
# Fixed checkpoint rows only. No matches, clock ticks or player data.
const Pages=preload("res://scripts/career_encounter_pages.gd")
const Rows=preload("res://scripts/career_row_codec.gd")
const OBSERVERS:=384
const PEERS:=512

func _initialize() -> void:
	_run.call_deferred()

func _mark(stage: String,start: int) -> void:
	print("RAM_DIARIES ",JSON.stringify({"stage":stage,"phase":OS.get_environment("SAVE_BENCH_PHASE"),
		"objects":Performance.get_monitor(Performance.OBJECT_COUNT),"bytes":OS.get_static_memory_usage(),
		"elapsed_us":Time.get_ticks_usec()-start,"entries":OBSERVERS*PEERS}))

func _run() -> void:
	var ledger:={}
	for j in PEERS:
		var book:={"events":{},"days":{},"last_day":1+j%4}
		for d in range(1,2+j%4):
			var event:=str(j*10+d)
			var row:={"event":event,"day":d,"map":"NUKE","role":"AWP","rating":1.25,"rating_model_version":2,"headshots":7,"kills":20}
			book.events[event]=row
			book.days[str(d)]=row
		ledger[Pages.PREFIX+str(j)]=book
	var local:={Pages.BRANCH:ledger}
	var wire:=Rows.encode(Rows.KNOWLEDGE,local)
	var world:={}
	var start:=Time.get_ticks_usec()
	_mark("start",start)
	for i in OBSERVERS:
		world[str(i)]=JSON.parse_string(wire)
	assert(Rows.restore(Rows.KNOWLEDGE,world,true,true))
	_mark("restored",start)
	var baseline: Dictionary=JSON.parse_string(JSON.stringify(local))
	for id in ["0","193","383"]:
		assert(Pages.portable_local(world[id])==baseline)
	var before:=Time.get_ticks_usec()
	for id in world:
		assert(Rows.encode(Rows.KNOWLEDGE,world[id])==wire)
	_mark("resaved",before)
	var saved: Dictionary=world["0"][Pages.BRANCH].duplicate()
	for j in [0,1,2,7,150,511]:
		var uid:=Pages.PREFIX+str(j)
		var fresh: Dictionary=Pages.expand(saved[uid])
		fresh["last_day"]=1000.0
		saved[uid]=fresh
		assert(Pages.expand(world["0"][Pages.BRANCH][uid]).last_day<1000)
	saved.erase(Pages.PREFIX+"6")
	var changed:={Pages.BRANCH:saved}
	var reread:={"x":JSON.parse_string(Rows.encode(Rows.KNOWLEDGE,changed))}
	assert(Rows.restore(Rows.KNOWLEDGE,reread,true,true))
	assert(Pages.portable_local(reread.x)==Pages.portable_local(changed))
	print("PASS large encounter restore, exact checkpoint, mutation isolation")
	quit()
