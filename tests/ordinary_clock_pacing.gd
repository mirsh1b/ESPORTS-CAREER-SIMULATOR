extends "res://scripts/main.gd"
## Exercise the real frame admission logic without loading or advancing a save.
var checkpoint_frame := false
var refresh_frame := false
var admitted := 0
var failures := 0

func _periodic_checkpoint(_before_capture: Callable = Callable()) -> bool:
	return checkpoint_frame

func _flush_live_page_refresh() -> bool:
	return refresh_frame

class Probe extends "res://scripts/clock/idle.gd":
	func run_clock_step(minutes: int, smooth: bool = false) -> void:
		ui.record_step(minutes,smooth)

func record_step(minutes: int, smooth: bool) -> void:
	_check(minutes==3 and smooth and not clock_step_active, "invalid calendar step")
	admitted+=1

func _check(ok: bool, message: String) -> void:
	if not ok:
		printerr("FAIL ordinary clock ",message)
		failures+=1

func _ready() -> void:
	set_process(false)
	clock_idle.set_process(false)
	var probe:=Probe.new(self)
	startup_complete=true
	career={"day":1}
	clock_running=true
	for rate in [1.0,5.0]:
		for fps in [30,120]:
			clock_speed=rate
			clock_accumulator=0.0
			admitted=0
			# 2.4 s, with alternating busy frames. End on an open frame.
			var frames := roundi(2.4*fps)
			for i in range(frames):
				clock_step_active=i%6==0
				checkpoint_frame=i%6==2
				refresh_frame=i%6==4
				var before:=admitted
				probe.tick(1.0/fps)
				if clock_step_active or checkpoint_frame or refresh_frame:
					_check(before==admitted,"overlap")
			# Allow for floating point rounding at the exact interval boundary.
			probe.tick(0.001)
			_check(admitted==int(4*rate),"cadence at %d FPS x%d"%[fps,rate])
			print("CLOCK_PACING fps=",fps," rate=",rate," steps=",admitted)

	clock_accumulator=0.0
	for flag in ["match_busy","activity_busy","planner_running","_player_boundary_pending","closing_career"]:
		set(flag,true)
		probe.tick(1.0)
		set(flag,false)
		_check(clock_accumulator==0.0,"accrued during "+flag)
	clock_running=false
	probe.tick(1.0)
	clock_running=true
	var dialog:=Control.new()
	dialog.name="RestOptions"
	add_child(dialog)
	probe.tick(1.0)
	dialog.free()
	_check(clock_accumulator==0.0,"accrued during pause or rest selection")
	clock_step_active=true
	probe.tick(10.0)
	_check(is_equal_approx(clock_accumulator,0.24),"unbounded catch-up")
	clock_step_active=false
	admitted=0
	probe.tick(0.001)
	_check(admitted==1,"multiple steps in one frame")
	clock_speed=ClockRates.CLOCK_MAX_SPEED
	clock_accumulator=0.0
	probe.tick(0.0)
	_check(admitted==2 and clock_accumulator==0.0,"MAX delayed")
	# A real idle coordinator must run even when the parent HUD is stopped.
	add_child(probe)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(admitted>2 and not is_processing(),"MAX requires the HUD")
	clock_running=false
	await get_tree().process_frame
	probe.free()
	var rolls:=preload("res://scripts/calendar/arrival_rolls.gd").new()
	if OS.get_processor_count()>=2:
		var ids:=["npc_a","npc_b"]
		rolls.request(7,1439,ids)
		ids.clear()
		for i in 60:
			if not rolls.at(8,0).is_empty(): break
			await get_tree().process_frame
		for day in [7,8]:
			var hour:=23 if day==7 else 0
			var block:=rolls.at(day,hour*60)
			_check(not block.is_empty(),"missing hourly rolls")
			if block.is_empty(): continue
			for id in ["npc_a","npc_b"]:
				var person:={"id":id}
				_check(block.aim[id]==NPCActivity.life_roll(person,day,"aim-minute/%d"%hour,60),"AIM roll")
				for q in 4:
					var window:=NPCActivity.ranked_window(day,hour*60+q*15)
					window.use_hour(block,q)
					var at:=window.prepared_index(id)
					_check((window.values[at] if at>=0 else block.ranked[q][id])==NPCActivity.life_roll(person,day,"ranked-arrival/%d"%(hour*4+q),10000),"FACEIT roll")
					var expected:=NPCActivity.life_roll(person,day,"monthly-ladder/%d"%(hour*4+q),100) if NPCActivity.personal_roll(person,"ladder-interest",100)<65 else 100
					_check((window.values[at+4] if at>=0 else block.monthly[q][id])==expected,"monthly roll")
					_check(NPCActivity._wants_ranked_in_window(person,window)==NPCActivity.wants_ranked(person,day,window.minute),"prepared intent")
	rolls.close()
	print("CLOCK_GUARDS failures=",failures)
	get_tree().quit(0 if failures==0 else 1)
