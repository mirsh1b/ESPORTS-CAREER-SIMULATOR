extends "res://scripts/aim_hub/common.gd"

const Ranked = preload("res://scripts/aim_hub/ranked.gd")

# Cash duels are unranked and settle both wallets in one synchronous transaction.
# Stable personality: a tiny minority actively seeks cash duels.
static func money_enthusiast(p: Dictionary) -> bool:
	return posmod(str(p.get("id","")).hash(),1000)<6

static func money_wants(p: Dictionary,day: int,hour: int) -> bool:
	var roll := Activity.life_roll(p,day,"cash-interest/%d"%hour,10000)
	return roll<(2400 if money_enthusiast(p) else 16)

static func money_search(c: Dictionary,mode: String,stake: int) -> Dictionary:
	if not mode in MODES or not stake in [5,25,50,100,250]: return {}
	if int(Pro.state(c).get("balance",0))<stake: return {}
	var day := int(c.get("day",1))
	var minute := int(c.get("calendar",{}).get("minute",Rules.queue_hour(c)*60))
	var hour := floori(float(minute)/60.0)
	var live := World.live_ids(c)
	for p in c.get("faceit_players",[]):
		var id := str(p["id"])
		if not money_wants(p,day,hour): continue
		if p.has("retired_day") or id in live or Moderation.banned(c,id) or Rules.is_blocked(c,id): continue
		if not Activity.can_train_aim(c,p,day,minute): continue
		if MODES[Activity.life_roll(p,day,"cash-mode/%d"%hour,MODES.size())]!=mode: continue
		var arrival := Activity.life_roll(p,day,"cash-arrival/%d"%hour,45)
		if minute%60<arrival or minute%60>=arrival+15: continue
		var cash := int(_cup_wallet(c,id).get("balance",0))
		if cash<stake*5 or absi(rating(c,p)-int(state(c)["elo"]))>600: continue
		var s := state(c)
		s["money_offer_day"] = day
		s["money_offer"] = {"id":id,"stake":stake,"mode":mode,"expires":minute+5,"text":load("res://scripts/aim_money_dialogue.gd").offer(Activity.life_roll(p,day,"cash-style",3),stake,Activity.life_roll(p,day,"cash-text/%d"%hour,1000000))}
		return s["money_offer"]
	return {}

static func money_offer(c: Dictionary) -> Dictionary:
	var s := state(c)
	var day := int(c.get("day",1))
	if int(s.get("money_offer_day",-1))==day:
		var existing: Dictionary = s.get("money_offer",{}) if s.get("money_offer",{}) is Dictionary else {}
		if not existing.is_empty() and int(existing.get("expires",-1))<int(c.get("calendar",{}).get("minute",0)):
			s["money_offer"] = {}
			return {}
		return existing
	s["money_offer_day"] = day
	s["money_offer"] = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = day*7919+441
	if rng.randf()>0.22: return {}
	var pool := Ranked.queue_pool(c,"RIFLE")
	for p in pool:
		var id := str(p["id"])
		var cash := mini(int(_cup_wallet(c,id).get("balance",0)),int(Pro.state(c).get("balance",0)))
		if not money_wants(p,day,Rules.queue_hour(c)) or cash<25 or absi(rating(c,p)-int(s["elo"]))>450: continue
		var stake := 5 if cash<125 else (25 if cash<500 else 50)
		var style := rng.randi_range(0,2)
		s["money_offer"] = {"id":id,"stake":stake,"mode":"RIFLE","expires":int(c.get("calendar",{}).get("minute",0))+10,"text":load("res://scripts/aim_money_dialogue.gd").offer(style,stake,rng.randi())}
		break
	return s["money_offer"]

static func _money_settle(c: Dictionary,a: String,b: String,stake: int,won: bool) -> bool:
	if a==b or not stake in [5,25,50,100,250]: return false
	var wa := _cup_wallet(c,a)
	var wb := _cup_wallet(c,b)
	if is_same(wa,wb) or int(wa.get("balance",0))<stake or int(wb.get("balance",0))<stake: return false
	wa["balance"] = int(wa["balance"])-stake
	wb["balance"] = int(wb["balance"])-stake
	if a!="you": wa["goals_spent"] = int(wa.get("goals_spent",0))+stake
	if b!="you": wb["goals_spent"] = int(wb.get("goals_spent",0))+stake
	var winner := wa if won else wb
	winner["balance"] = int(winner["balance"])+2*stake
	if (a if won else b)!="you": winner["prizes"] = int(winner.get("prizes",0))+2*stake
	return true
