extends SceneTree

const Presence=preload("res://scripts/npc_activity/presence.gd")

# Compare the optimized planning pass with the individual public queries.
# Use the same identity on subsequent days and after same-day changes.
func _check(p: Dictionary,day: int) -> void:
	var kind:=Presence.category(p)
	var allowed:=not Presence.personal_day_off(p,day) and not Presence.marathon(p,day)
	assert(Presence._training_day(p,day,kind)==allowed)
	var previous:=Presence.schedule(p,day-1)
	var today:=Presence.schedule(p,day)
	var duration:=Presence.Form.npc_sleep_target(p,day)
	var start:=previous.y+30 if previous.x>previous.y else clampi(previous.y-1440+30,-360,0)
	if previous.x<=previous.y and Presence.chronotype(p)=="MORNING":
		start=mini(start,today.x-duration)
	var end:=clampi(ceili(float(start+duration)/15.0)*15,15,1440-15)
	var work:=Presence.work_window(p,day)
	if work!=Vector2i.ZERO:
		end=mini(end,work.x)
		if end-start<duration:
			start=maxi(end-duration,Presence.work_window(p,day-1).y-1440)
		assert(start<end and end<=work.x)
	assert(Presence.sleep_window(p,day)==Vector2i(start,end))

func _initialize() -> void:
	var native:=Presence.native_daily_enabled
	for enabled in [false,true]:
		if enabled and not native: continue
		Presence.native_daily_enabled=enabled
		for i in 80:
			var p:={"id":"npc_%04d"%i,"skill":float(40+i%45),"development":{"age":16+i%25},"career_life":{"club":"","mix":"mix_1" if i%7==0 else ""}}
			if i%13==0: p.staff_start=8
			for day in [1,2,5,6,7,30,365]:
				p.career_life.club=""
				p.ranked_psychology={"reaction":"REST","until":day}
				_check(p,day)
				p.career_life.club="unknown"
				p.ranked_psychology.reaction="CHASE"
				_check(p,day)
		for id in Presence.Athlete.DATA:
			var athlete:={"id":id,"condition":{"sleep_debt_minutes":720.0}}
			for day in [1,2,7,320,500]:
				var span:=Presence.sleep_window(athlete,day)
				assert(span.y==420 and span.y-span.x>=Presence.Form.npc_sleep_target(athlete,day))
	Presence.native_daily_enabled=native
	print("PASS sleep windows and training availability, native=",native)
	quit()
