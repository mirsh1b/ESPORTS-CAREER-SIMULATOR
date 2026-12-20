extends SceneTree
const World=preload("res://scripts/faceit_world.gd")
const Data=preload("res://scripts/game_data.gd")
const Scheduler=preload("res://scripts/compute_scheduler.gd")
const Activity=preload("res://scripts/npc_activity.gd")
const Clock=preload("res://scripts/career_calendar.gd")
const Live=preload("res://scripts/live_faceit.gd")

# Same private worker and initial conditions for both paths. No save slots.
func _initialize() -> void:
	call_deferred("_start")

func _start() -> void:
	var baseline: Array=[]
	for phase in ["before","after"]:
		var worker:=Thread.new()
		if worker.start(_sample.bind(phase))!=OK:
			quit(1)
			return
		while worker.is_alive(): await process_frame
		var result: Variant=worker.wait_to_finish()
		if not result is Array or result.is_empty() or (phase=="after" and result!=baseline):
			push_error("Generation state mismatch or incomplete simulation")
			quit(1)
			return
		baseline=result
	print("GENERATION_INDEX_PASS")
	quit()

func _sample(phase: String) -> Array:
	Scheduler.register_coordinator(true)
	Activity.begin_generation_memo()
	seed(123456)
	var c=Data.fresh_career()
	c.world_seed="123456"
	c.injury_seed=123456
	c.npc_generations={"birth_seed_v2":"max-probe-v1"}
	c._world_generation_active=true
	World.ensure_world(c,Callable(),false)
	var live=Live.new()
	live.dedicated_coordinator=true
	var metrics={"trace":1}
	var profile={"dm_us":0,"live_us":0,"midnight_us":0}
	var dispatch=Clock.DispatchIndex.new() if phase=="after" else null
	if dispatch!=null:
		dispatch.generation=true
		dispatch.max_profile=metrics
	var segment=func(start,minutes,excluded):
		var t=Time.get_ticks_usec()
		live.advance(c,start,minutes,excluded,null,dispatch,metrics)
		profile.live_us+=Time.get_ticks_usec()-t
	print("START ",phase," ",c.faceit_players.size()," ",Clock.state(c).minute)
	var begin=Time.get_ticks_usec()
	Clock.advance(c,360,true,["you"],null,segment,profile,Callable(),Callable(),Callable(),{},false,dispatch)
	print("TIME ",phase," ",Time.get_ticks_usec()-begin," ",profile," ",metrics)
	var engines={}
	for id in live.simulators:
		var sim=live.simulators[id]
		engines[id]=[str(sim.rng.state),sim.result]
	var state:=live.state(c)
	var result: Array=[]
	if c.day==1 and Clock.state(c).minute==840 and state.completed_rounds>0 and state.get("recovery_rooms",[]).is_empty():
		result=[state.completed_maps,state.completed_rounds,JSON.stringify(c,"",true,true).sha256_text(),
			JSON.stringify(engines,"",true,true).sha256_text(),randi()]
	print("CHECK ",phase," ",result)
	Activity.end_generation_memo()
	Scheduler.unregister_coordinator()
	return result
