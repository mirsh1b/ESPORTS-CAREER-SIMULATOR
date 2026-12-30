extends "res://tests/aim_cup_clock_test.gd"

# At 18:59 the 21:00 scrim is outside the normal 100-minute busy window.
# Replay the same waitlist with one rival already committed to that scrim.
func _run() -> void:
	var c:=_fixture(["you"],1)
	_at(c,1139)
	var pool: Array=[]
	for p in c.faceit_players: pool.append(p.id)
	var reg:=_reg(c)
	reg.queue=pool
	reg.slots=[]
	reg.waiting=[]
	for i in pool.size():
		reg.slots.append(1130)
		reg.waiting.append(i)
	reg.cursor=pool.size()
	var free=c.duplicate(true)
	Aim.sync_cups(free)
	var joined: Array=_reg(free).roster
	assert(joined.size()>1)
	var id: String=joined[1]
	c.team_life={"scrim_slots":{"1":[{"day":1,"start":1260,"teams":[{"roles":{"you":"IGL"}},{"roles":{id:"AWP"}}]}]}}
	assert(Activity.can_train_aim(c,Aim.Accounts.owner(c,id),1,1139,{},0))
	Aim.sync_cups(c)
	assert(not id in reg.roster)
	assert(Aim._cup_wallet(c,id).balance==100)
	print("PASS 18:59 real signup retry accepted without booking and blocked for 21:00 rival")
	quit()
