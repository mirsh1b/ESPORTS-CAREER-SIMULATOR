extends "res://scripts/aim_hub/common.gd"

const _EMPTY_READ := {}
const _CLUB_TIERS := ["T3","T2","T1"]

# Participation follows the player's actual competitive tier, not celebrity names or raw aim.
static func activity_group(c: Dictionary, p: Dictionary) -> String:
	var raw_life: Variant=p.get("career_life")
	var life: Dictionary=raw_life if raw_life is Dictionary else _EMPTY_READ
	var tag := str(life.get("club",""))
	if not tag.is_empty():
		var market: Dictionary = c.get("club_market",_EMPTY_READ).get("clubs",_EMPTY_READ).get(tag,_EMPTY_READ)
		if not market.is_empty():
			return _CLUB_TIERS[clampi(int(market.get("tier",0)),0,2)]
		var tier := str(c.get("living_world",_EMPTY_READ).get("clubs",_EMPTY_READ).get(tag,_EMPTY_READ).get("tier","T3"))
		return tier if tier in _CLUB_TIERS else "T3"

	# The human career's stage preserves professional history after a contract ends.
	if p.has("player_name"):
		var stage := ProCareer.stage(p)
		if stage == 2: return "SEMI_PRO"
		if stage >= 3: return _CLUB_TIERS[clampi(stage-3,0,2)]

	# NPC mix players and amateur-circuit entrants are semi-professionals even
	# when their FACEIT Elo or match count is still modest.
	var pro_career: Variant=p.get("pro_career")
	if pro_career is Dictionary:
		var contract: Variant=pro_career.get("contract")
		if contract is Dictionary and not str(contract.get("tag","")).is_empty():
			var contract_tier := str(contract.get("tier","T3"))
			return contract_tier if contract_tier in _CLUB_TIERS else "T3"
		var amateur: Variant=pro_career.get("amateur")
		if amateur is Dictionary and not amateur.is_empty(): return "SEMI_PRO"
		var amateur_circuit: Variant=pro_career.get("amateur_circuit")
		if amateur_circuit is Dictionary and not amateur_circuit.is_empty(): return "SEMI_PRO"

	# Without a club, only a mix can still qualify an NPC here. Keep the
	# shared category rules for streamers in a mix and human career stages.
	if not str(life.get("mix","")).is_empty() or p.has("player_name"):
		var category := Activity.category(p)
		if category == "SEMI_PRO" or category in _CLUB_TIERS: return category
	if int(p.get("elo",650))>=1800 or int(p.get("matches",0))>=650 or bool(p.get("streamer_pack",false)):
		return "GRINDER"
	return "FREE"

# The first evening cup is a rookie event. Human eligibility stays strict;
# the NPC exceptions below are deliberately tiny and deterministic.
static func novice_cup_eligible(c: Dictionary,p: Dictionary) -> bool:
	return activity_group(c,p)=="FREE"

static func rookie_cup_special_chance(c: Dictionary,p: Dictionary) -> float:
	var npc_category := str(p.get("npc_category","")).to_upper()
	var occupation := str(p.get("npc_occupation","")).to_upper()
	var performer_schedule := str(p.get("performer_schedule_profile","")).to_upper()
	if npc_category=="PRO": return ROOKIE_PRO_CHANCE
	if npc_category=="STREAMER" or bool(p.get("streamer_pack",false)) or occupation=="PERFORMER" or performer_schedule in ["SCREEN","MUSIC"]:
		return ROOKIE_MEDIA_CHANCE
	if npc_category=="SEMI_PRO":
		return ROOKIE_PRO_CHANCE
	var group := activity_group(c,p)
	return ROOKIE_PRO_CHANCE if group in ["SEMI_PRO","T1","T2","T3"] else 0.0

static func rookie_cup_worker_multiplier(c: Dictionary,p: Dictionary,wallet: Dictionary) -> float:
	if activity_group(c,p)!="FREE":
		return 1.0
	var npc_category := str(p.get("npc_category","")).to_upper()
	var occupation := str(p.get("npc_occupation","")).to_upper()
	if npc_category in ["PRO","STREAMER"] or bool(p.get("streamer_pack",false)) or occupation=="PERFORMER":
		return 1.0
	if Activity.category(p) not in ["CASUAL","STUDENT","VETERAN"]:
		return 1.0
	if int(wallet.get("balance",0))>ROOKIE_WORKER_CASH_LIMIT:
		return 1.0
	if _cup_daily_income(c,p,wallet)>ROOKIE_WORKER_DAILY_INCOME_LIMIT:
		return 1.0
	return ROOKIE_WORKER_MULTIPLIER

static func _rookie_cup_npc_allowed(c: Dictionary,p: Dictionary,reg: Dictionary) -> bool:
	var id := str(p.get("id",""))
	if id.is_empty() or id=="you":
		return novice_cup_eligible(c,p)
	var chance := rookie_cup_special_chance(c,p)
	if chance<=0.0:
		return novice_cup_eligible(c,p)
	var day := int(reg.get("day",c.get("day",1)))
	var roll := float(Activity.life_roll(p,day,"cup-choice/"+str(reg.get("id","")),10000))/10000.0
	return roll<chance

static func _club_played_today(c: Dictionary, p: Dictionary, day: int) -> bool:
	var tag := str(p.get("career_life",{}).get("club",""))
	if tag.is_empty():
		return false
	for event in c.get("tournaments",{}).get("events",[]):
		if not event is Dictionary or not tag in event.get("teams",[]):
			continue
		for fixture in event.get("matches",[]):
			if fixture is Dictionary and int(fixture.get("day",-1))==day and tag in [str(fixture.get("a","")),str(fixture.get("b",""))]:
				return true
	return false

# The live AIM ledger stops extra motivation immediately on reaching a goal,
# even before the next staggered profile review.
static func _ambition_weight(c: Dictionary,p: Dictionary,day: int,cup: bool = false) -> float:
	var identity: Variant=p.get("link_identity")
	if not identity is Dictionary: return 1.0
	var row: Variant=identity.get("profile_ambition")
	if not row is Dictionary: return 1.0
	var kind := str(row.get("kind",""))
	var key := "cup_titles" if cup and kind=="AIM_CUPS" else ("played" if not cup and kind=="AIM_DUELS" else ("wins" if not cup and kind=="AIM_WINS" else ""))
	if key.is_empty(): return 1.0
	var stats: Dictionary=c.get("aim_hub",_EMPTY_READ).get("npc_stats",_EMPTY_READ).get(str(p.get("id","")),_EMPTY_READ)
	return Activity.ambition_interest(p,day,"AIM_CUP" if cup else "AIM",int(stats.get(key,0)))

static func activity_weight(c: Dictionary, p: Dictionary, cup: bool = false, day: int = -2147483648, first_prize: int = 200) -> float:
	var activity_day := int(c.get("day",1)) if day==-2147483648 else day
	var condition: Variant=p.get("condition")
	if p.has("retired_day") or (condition is Dictionary and condition.has("injury") and Injuries.blocked(p,activity_day)):
		return 0.0
	return _group_weight(c,p,cup,activity_day,first_prize,activity_group(c,p))

static func _group_weight(c: Dictionary,p: Dictionary,cup: bool,activity_day: int,first_prize: int,group: String) -> float:
	var weights := _CUP_INTEREST_WEIGHTS if cup else _DUEL_INTEREST_WEIGHTS
	var weight := float(weights[group])
	# Stable individual interests, so not every free agent is an AIM grinder.
	weight *= 0.75+float(posmod(str(p.get("id","")).hash(),51))/100.0
	if group in _CLUB_TIERS:
		var tag := str(p["career_life"]["club"])
		var club: Dictionary = c.get("club_market",_EMPTY_READ).get("clubs",_EMPTY_READ).get(tag,_EMPTY_READ)
		var roster: Variant=club.get("roster",[])
		# Ordinary duels never read the matched salary. Keep the legacy
		# iteration for unusual non-array data, and the original cup math.
		if cup or not roster is Array:
			for deal in roster:
				if deal is Dictionary and str(deal.get("id",""))==str(p.get("id","")):
					# Compare the actual winner prize with a week of salary.
					if cup:
						weight *= 0.15+0.85*clampf(float(first_prize)/maxf(float(first_prize),float(deal.get("daily",0))*7.0),0.0,1.0)
					break
	if cup:
		weight *= clampf((60.0-float(Form.ensure(p)["fatigue"]))/30.0,0.0,1.0)
	else:
		var fatigue := float(Form.ensure(p)["fatigue"])
		weight *= clampf((70.0-fatigue)/35.0,0.0,1.0)
	if not cup:
		weight *= Activity.daily_mode_interest(p,activity_day,"AIM") if activity_day!=1 else 1.0
	weight *= _ambition_weight(c,p,activity_day,cup)
	return clampf(weight,0.0,1.0)

# Weighted sampling without replacement; a low-weight pro can still enter.
static func cup_rating(c: Dictionary,p: Dictionary) -> int:
	return _cup_rating_from_state(state(c),p)

static func _cup_rating_from_state(s: Dictionary,p: Dictionary) -> int:
	if int(s["rating_version"])>=RATING_VERSION: return _rating_from_state(s,p)
	# A low earned AIM rating cannot disguise elite mechanics.
	var a := Attributes.ensure(p)
	var average := (_weighted(a["attributes"],"RIFLE")+_weighted(a["attributes"],"PISTOL")+_weighted(a["attributes"],"AWP"))/3.0
	var baseline := roundi(1000.0+(average-35.0)*24.0)
	return maxi(baseline,_rating_from_state(s,p))

# Private financial preference, stable per identity. No score/skill changes,
# no account aliases, no save mutation and no simulation RNG consumption.
static func _cup_trait(p: Dictionary,salt: String) -> float:
	return float(Activity.life_roll(p,0,"cup-personality/"+salt,10001))/10000.0

static func _cup_daily_income(c: Dictionary,p: Dictionary,wallet: Dictionary) -> float:
	var income := maxf(0.0,float(wallet.get("recent_salary",0))/7.0)
	var tag := str(p.get("career_life",{}).get("club",""))
	if not tag.is_empty():
		for deal in c.get("club_market",{}).get("clubs",{}).get(tag,{}).get("roster",[]):
			if deal is Dictionary and str(deal.get("id",""))==str(p.get("id","")):
				income=maxf(income,float(deal.get("daily",0)))
				break
	return income

# At opening use the advertised ceiling to shortlist interested people.
# At their actual signup time estimate the final pot from paid fees plus a
# conservative forecast of the remaining window. It is not a guaranteed prize.
static func cup_interest_pool(reg: Dictionary,at: int,ceiling: bool=false) -> int:
	if not pooled_prizes(reg): return prize_pool(reg)
	var maximum := maxi(0,int(reg.get("capacity",0))*entry_fee(reg))
	if ceiling: return maximum
	var collected := collected_fees(reg)
	var span := maxi(1,int(reg.get("close",at))-int(reg.get("open",at)))
	var remaining := clampf(float(int(reg.get("close",at))-at)/float(span),0.0,1.0)
	if int(reg.get("interest_version",0))<2:
		return maxi(collected,mini(maximum,collected+roundi(float(maximum)*0.68*remaining)))
	# Blend an early conservative prior with the observed paid signup pace.
	# Count the potential entrant's own fee, without actually charging it.
	var elapsed := 1.0-remaining
	var observed := float(collected)/maxf(0.10,elapsed)
	var pace := lerpf(float(maximum)*0.68,observed,clampf(elapsed,0.0,1.0))
	var forecast := collected+roundi(pace*remaining)+entry_fee(reg)
	return maxi(collected,mini(maximum,forecast))

# Willingness is not a lottery weight that must eventually fill all slots.
# High-income players value their time; enthusiasts retain non-cash motives.
# A player's estimate uses public ranked performance, never hidden match
# power or a prediction from the duel engine. Unrated AIM accounts fall
# back to FACEIT Elo rather than being treated as mechanically helpless.
static func _cup_public_strength(c: Dictionary,p: Dictionary) -> float:
	var id := str(p.get("id",""))
	var s: Dictionary=c.get("aim_hub",{})
	var faceit := clampf(float(Accounts.value(c,"main","elo",650) if id=="you" else p.get("elo",650)),100.0,5000.0)
	var played := int(s.get("played",0)) if id=="you" else int(s.get("npc_stats",{}).get(id,{}).get("played",0))
	var aim_elo := float(s.get("elo",0)) if id=="you" else float(s.get("npc_delta",{}).get(id,0))
	# Earned AIM ratings starting at zero are not calibrated for new accounts.
	var evidence := clampf(float(played)/40.0,0.0,0.45) if int(s.get("rating_version",0))>=RATING_VERSION and aim_elo>=500.0 else 0.0
	return lerpf(faceit,clampf(aim_elo,100.0,4000.0),evidence)

static func _cup_public_field(c: Dictionary,reg: Dictionary) -> float:
	var total := 0.0
	var count := 0
	for raw in reg.get("roster",[]):
		var id := str(raw)
		var person: Dictionary=c if id=="you" else Accounts.owner(c,id)
		if person.is_empty(): continue
		# The career dictionary does not always contain the synthetic ID.
		if id=="you":
			person={"id":"you"}
		total+=_cup_public_strength(c,person)
		count+=1
	var baseline := 1200.0+float(int(reg.get("capacity",16))-16)*10.0
	# A handful of early signups is not a representative field.
	return (total+baseline*6.0)/float(count+6)

# Bounded memory of actual settled cups, separate from ordinary duel streaks.
# Recent costly losses discourage entry; there is no loss-chasing bonus.
static func _cup_experience_factor(c: Dictionary,p: Dictionary,reg: Dictionary,day: int) -> float:
	var stats: Dictionary=c.get("aim_hub",{}).get("npc_stats",{}).get(str(p.get("id","")),{})
	var history: Variant=stats.get("recent_cups",[])
	if not history is Array: return 1.0
	var fee := entry_fee(reg)
	var mode := str(reg.get("mode",""))
	var weight_sum := 0.0
	var disappointment := 0.0
	var satisfaction := 0.0
	var recent_load := 0.0
	for result in history:
		if not result is Dictionary: continue
		var age := day-int(result.get("day",day))
		if age<0 or age>28: continue
		var weight := pow(0.5,float(age)/7.0)
		var same_mode := str(result.get("mode",""))==mode
		var paid := maxi(0,int(result.get("fee",0)))
		var prize := maxi(0,int(result.get("prize",0)))
		var net := prize-paid
		if fee>0 and paid>0:
			weight_sum+=weight
			if net<0: disappointment+=weight
			elif net>0: satisfaction+=weight*minf(1.0,float(net)/maxf(1.0,float(paid)*4.0))
		if same_mode and age<=7 and int(result.get("wins",0))>0:
			satisfaction+=weight*0.12
		if age<=2: recent_load+=weight
	var caution := lerpf(0.16,0.42,1.0-_cup_trait(p,"risk"))
	var loss_factor := 1.0-caution*disappointment/(2.0+weight_sum)
	var success_factor := 1.0+minf(0.12,satisfaction*0.035)
	var variety_factor := 1.0-minf(0.20,recent_load*0.04)
	return clampf(loss_factor*success_factor*variety_factor,0.65,1.12)

# Use only the advertised AIM roster, established social bonds and actual
# prior cup pairings. Never inspect hidden aliases or the candidate queue.
static func _cup_social_factor(c: Dictionary,p: Dictionary,reg: Dictionary,day: int,field: float) -> float:
	var id := str(p.get("id",""))
	var life: Dictionary=p.get("career_life",{})
	var bonds: Dictionary=life.get("social_bonds",{}) if life.get("social_bonds",{}) is Dictionary else {}
	var legacy: Dictionary=life.get("relations",{}) if life.get("relations",{}) is Dictionary else {}
	var known := {}
	var roster: Array=reg.get("roster",[])
	for raw in roster:
		var other := str(raw)
		if other.is_empty() or other==id or other.begins_with("npc_alt_"): continue
		known[other]=true
	if known.is_empty(): return 1.0
	var friend_pull := 0.0
	var friction := 0.0
	var sociability := _cup_trait(p,"social-cup")
	var competitive := _cup_trait(p,"competitive")
	for other in known:
		# Player-account social state can belong to an active alternate.
		# Only direct AIM encounters below may affect interest in "you".
		if other=="you": continue
		var record: Variant=bonds.get(other,{})
		if record is Dictionary and not record.is_empty():
			var trust := clampf(float(record.get("trust",40))/100.0,0.0,1.0)
			var tension := clampf(float(record.get("tension",0))/100.0,0.0,1.0)
			if record.get("status","")=="FRIEND":
				friend_pull+=trust*(1.0-tension)
			elif record.get("status","")=="FORMER" or tension>=0.55:
				friction+=tension
		elif legacy.has(other):
			var score := int(legacy[other])
			if score>=2: friend_pull+=minf(0.7,float(score)*0.10)
			elif score<0: friction+=minf(0.8,float(-score)*0.10)
	var history: Variant=c.get("aim_hub",{}).get("npc_stats",{}).get(id,{}).get("recent_cups",[])
	var encounters := {}
	if history is Array:
		for item in history:
			if not item is Dictionary: continue
			var age := day-int(item.get("day",day))
			if age<0 or age>28: continue
			var weight := pow(0.5,float(age)/10.0)
			var pairs: Variant=item.get("opponents",[])
			if not pairs is Array: continue
			for pair in pairs:
				if not pair is Dictionary: continue
				var other := str(pair.get("id",""))
				if not known.has(other): continue
				# Familiar opponents and a competitive rematch, not revenge
				# for a financial loss. Never reward the amount lost.
				var encounter_weight := weight*(1.0 if not bool(pair.get("won",false)) else 0.55)
				encounters[other]=maxf(float(encounters.get(other,0.0)),encounter_weight)
	var rematch := 0.0
	for other in encounters: rematch+=float(encounters[other])
	var own := _cup_public_strength(c,p)
	var strength_gap := clampf((field-own)/1400.0,-0.5,0.75)
	var prestige := strength_gap*lerpf(0.03,0.24,competitive)*minf(1.0,float(known.size())/6.0)
	# Weak fields can still appeal financially. Prestige is a small
	# independent sporting motive, not an actual change in match odds.
	var social := minf(0.16,friend_pull*lerpf(0.025,0.085,sociability))
	var rivalry := minf(0.15,rematch*lerpf(0.025,0.09,competitive))
	var avoidance := minf(0.18,friction*lerpf(0.10,0.045,competitive))
	return clampf(1.0+prestige+social+rivalry-avoidance,0.72,1.32)

const _CUP_MINIMUM := {"FREE":12.0,"GRINDER":15.0,"SEMI_PRO":35.0,"T3":42.0,"T2":85.0,"T1":145.0}
const _CUP_BASE := {"FREE":0.48,"GRINDER":0.94,"SEMI_PRO":0.62,"T3":0.60,"T2":0.53,"T1":0.46}

# All candidates see the same advertised pot during one synchronous opening.
# A later registration visit always reads the current fees and forecast.
static func _cup_terms(reg: Dictionary,at: int,ceiling: bool,fee: int) -> Dictionary:
	var prize:=float(cup_interest_pool(reg,at,ceiling))
	var runner:=float(floori(prize*0.20))
	var capacity:=maxi(2,int(reg.get("capacity",16)))
	var projected:=capacity if ceiling else clampi(roundi(prize/float(maxi(1,fee))),2,capacity) if fee>0 else capacity
	var stages:=maxi(1,ceili(log(float(projected))/log(2.0)))
	return {"first":maxf(0.0,prize-runner-float(fee)),"winner":prize-runner,"runner":runner,"count":projected,"stages":stages}

static func cup_willingness(c: Dictionary,p: Dictionary,reg: Dictionary,day: int,at: int,ceiling: bool=false,field: float=-1.0,opening: Dictionary={},known_group: String="") -> float:
	var id := str(p.get("id",""))
	if id.is_empty() or id=="you" or id.begins_with("npc_alt_") or p.has("retired_day") or bool(p.get("retired",false)): return 0.0
	var rookie := str(reg.get("eligibility_band",""))=="ROOKIE"
	var special_chance := rookie_cup_special_chance(c,p) if rookie else 0.0
	if rookie and special_chance<=0.0 and not novice_cup_eligible(c,p): return 0.0
	var group := activity_group(c,p) if known_group.is_empty() else known_group
	var wallet: Dictionary=c.get("skin_market",{}).get("npc",{}).get(id,{})
	var fee := entry_fee(reg)
	var cash := maxi(0,int(wallet.get("balance",0)))
	if fee>cash: return 0.0
	# Pro/semi-pro and media identities have a fixed, extremely rare chance.
	# Their normal salary, fame and social factors must not inflate it.
	if special_chance>0.0: return special_chance
	var affinity := _cup_trait(p,"competitive")
	var money_drive := _cup_trait(p,"money")
	var risk := _cup_trait(p,"risk")
	var income := _cup_daily_income(c,p,wallet)
	var professional := group in ["T1","T2","T3"]
	var minimum := float(_CUP_MINIMUM[group])
	# The same player can become more selective after earning a contract.
	minimum *= lerpf(0.55,1.65,_cup_trait(p,"reservation-price"))
	minimum += income*(0.75 if professional else 0.35)
	minimum += minf(75.0,sqrt(float(cash))*0.40)
	var terms:=_cup_terms(reg,at,ceiling,fee) if opening.is_empty() else opening
	var first: float=terms.first
	var attraction := first/(first+maxf(1.0,minimum))
	if professional: attraction*=attraction
	# Estimate the chance of reaching the money over the projected draw.
	# This is subjective confidence, not an actual change to match odds.
	var projected_count: int=terms["count"]
	var stages: int=terms.stages
	var opponent := field if field>=0.0 else _cup_public_field(c,reg)
	var confidence := lerpf(-160.0,160.0,_cup_trait(p,"confidence"))
	var single := clampf(1.0/(1.0+pow(10.0,(opponent-_cup_public_strength(c,p)-confidence)/950.0)),0.20,0.80)
	var final_chance := pow(single,maxi(0,stages-1))
	var winner_chance := final_chance*single
	var runner_chance := final_chance*(1.0-single)
	var expected := winner_chance*float(terms.winner)+runner_chance*float(terms.runner)-float(fee)
	var odds_factor := clampf(0.55+final_chance*float(projected_count)*0.20,0.55,1.35)
	var value_factor := clampf(1.0+expected/maxf(12.0,minimum)*0.50,0.55,1.30)
	attraction*=odds_factor*value_factor
	# A long evening is more expensive for contracted pros and less
	# attractive when the NPC prefers a short practice session.
	var time_cost := float(stages+1)*15.0
	attraction*=1.0/(1.0+time_cost/(240.0 if professional else 480.0))

	# Savings goals raise the appeal of a meaningful payout, but a large
	# entry fee relative to liquid cash still discourages risk.
	var goal_cost := maxi(0,int(wallet.get("goal_cost",0)))
	var goal_day := int(wallet.get("goal_day",day+90))
	var urgency := 0.0
	if goal_cost>cash and goal_day>=day and goal_day-day<=30:
		urgency=clampf(float(goal_cost-cash)/maxf(1.0,float(goal_cost)),0.0,1.0)*0.20
	var financial := (0.65+0.70*money_drive+urgency)*attraction
	var sport := (0.012+0.075*affinity*affinity) if professional else (0.055+0.23*affinity)
	var base := float(_CUP_BASE[group])
	var willingness := base*(sport+financial)
	if fee>0:
		var share := float(fee)/maxf(1.0,float(cash))
		var caution := 1.15 if wallet.get("style","")=="SAVER" else 0.75
		willingness*=1.0-clampf(share*lerpf(1.65,0.65,risk)*caution,0.0,0.90)
	# The opening scan already normalized this person's condition in _group_weight.
	var fatigue := float(Form.ensure(p)["fatigue"]) if opening.is_empty() else float(p.condition.fatigue)
	willingness*=clampf((60.0-fatigue)/30.0,0.0,1.0)
	willingness*=0.75+0.50*float(Activity.life_roll(p,day,"cup-mood",101))/100.0
	if int(reg.get("interest_version",0))>=3:
		# Weapons preference is independent of skill: an AWP specialist may
		# still enjoy pistol cups. It is never a hard restriction.
		var mode := str(reg.get("mode","RIFLE"))
		var affinity_for_mode := lerpf(0.80,1.20,_cup_trait(p,"mode/"+mode))
		var role := str(p.get("preferred_role","")).to_upper()
		if role=="AWP" and mode=="AWP": affinity_for_mode*=1.14
		willingness*=affinity_for_mode
	# The special identity retains a genuine competitive preference, but
	# never receives an unconditional invitation or a free entry.
	if Special.is_identity(id) and Special.wants_cup(day):
		willingness*=1.30
	if int(reg.get("interest_version",0))>=4:
		willingness*=_cup_experience_factor(c,p,reg,day)
	if int(reg.get("interest_version",0))>=5:
		# The opening shortlist is an upper bound: a friend or opponent
		# who signs up later may give a previously undecided NPC a reason.
		# Actual signup always uses the observed field and relationships.
		willingness*=1.32 if ceiling else _cup_social_factor(c,p,reg,day,opponent)
	if rookie:
		willingness*=rookie_cup_worker_multiplier(c,p,wallet)
	willingness*=_ambition_weight(c,p,day,true)
	return clampf(willingness,0.0,0.92)

# A second registration must not overwrite an existing booking. A knocked
# out player can register again even while the old bracket is still live.
static func _cup_entry_conflict(c: Dictionary,id: String,reg: Dictionary) -> bool:
	var start := int(reg.get("close",0))
	var finish := int(reg.get("deadline_stamp",start+120))
	if preload("res://scripts/scrim_slots.gd").blocks_aim(c,id,start): return true
	# A signup before preparation starts must not overlap a booked team cup.
	var event: Dictionary=c.get("pro_career",_EMPTY_READ).get("amateur_circuit",_EMPTY_READ).get("event",_EMPTY_READ)
	if event.get("reserved",_EMPTY_READ).has(id):
		var kickoff:=Activity.LifeTime.stamp(int(event.get("day",0)),Activity.LifeTime.FIXTURE_TIME)
		var maps:=3 if int(event.get("round",0))==1 and int(event.get("final_bo",1))==3 else 1
		if start<kickoff+100*maps and finish>kickoff: return true
	for other in c.get("aim_hub",{}).get("daily_cups",[]):
		if not other is Dictionary or str(other.get("id",""))==str(reg.get("id","")): continue
		if other.get("status","") not in ["OPEN","STARTED"] or not id in other.get("roster",[]): continue
		if int(reg.get("interest_version",0))>=6:
			if other["status"]=="OPEN": return true
			var active: Dictionary=other.get("bracket",{})
			if active.is_empty(): active=c.get("aim_hub",{}).get("cup",{})
			if id in active.get("remaining",[]): return true
			continue
		var other_start := int(other.get("close",0))
		var other_finish := int(other.get("deadline_stamp",other_start+120))
		if start<other_finish and other_start<finish: return true
	return false

# Optional preference for saving one's evening for a later, more attractive
# cup. The comparison uses only public event information, not other NPCs'
# hidden intentions. A possible future event is not a guaranteed seat.
static func _prefers_later_cup(c: Dictionary,p: Dictionary,reg: Dictionary,day: int,at: int,current: float) -> bool:
	var id := str(p.get("id",""))
	var start := int(reg.get("close",0))
	var finish := int(reg.get("deadline_stamp",start+120))
	var best := current
	for other in c.get("aim_hub",{}).get("daily_cups",[]):
		if not other is Dictionary or other.get("status","") not in ["OPEN","PENDING"]: continue
		if int(other.get("format_version",0))!=EVENING_VERSION or str(other.get("id",""))==str(reg.get("id","")): continue
		var later := int(other.get("close",0))
		if later<=start or later<=at or later>=day*1440: continue
		if other.get("roster",[]).size()>=int(other.get("capacity",0)) or id in other.get("roster",[]): continue
		if _cup_entry_conflict(c,id,other): continue
		if not Activity.commitment(c,p,day,posmod(later,1440)).is_empty(): continue
		var evaluation_at := maxi(at,int(other.get("open",at)))
		# Pending events use the same new preference model before their
		# own shortlist has been generated; never mutate their real state.
		var offer: Dictionary=other
		if not bool(other.get("queue_ready",false)):
			offer=other.duplicate()
			offer["interest_version"]=5
		var chance := cup_willingness(c,p,offer,day,evaluation_at,false)
		var choice := float(Activity.life_roll(p,day,"cup-choice/"+str(other.get("id","")),10000))/10000.0
		if choice>=chance: continue
		# Waiting and uncertain availability reduce the value of the alternative.
		var patience := _cup_trait(p,"wait-for-prize")
		var delay := float(later-start)
		var overlap := later<finish+30
		var discount := lerpf(0.65,0.93,patience)/(1.0+delay/960.0)
		if not overlap: discount*=0.78
		best=maxf(best,chance*discount)
	if best<=current+0.015: return false
	var preference := clampf((best-current)/maxf(0.05,best)*lerpf(0.55,1.0,_cup_trait(p,"wait-for-prize")),0.0,0.90)
	return float(Activity.life_roll(p,day,"cup-defer/"+str(reg.get("id","")),10000))/10000.0<preference

static func _wants_evening_cup(c: Dictionary,p: Dictionary,reg: Dictionary,day: int,at: int,ceiling: bool=false,field: float=-1.0) -> bool:
	var roll := float(Activity.life_roll(p,day,"cup-choice/"+str(reg.get("id","")),10000))/10000.0
	return roll<cup_willingness(c,p,reg,day,at,ceiling,field)

static func _cup_candidates(c: Dictionary, rng: RandomNumberGenerator, count: int, excluded: Array = [], first_prize: int = 200, max_elo: int = 0, prefer_special: bool = false, evening: Dictionary = {}, order_at_registration: bool = false) -> Array:
	var candidates: Array = []
	# One snapshot for this synchronous selection: no match can begin/end
	# while the candidates are being collected. Preserve the same owner IDs,
	# filters, iteration order, weights and RNG consumption.
	var day := int(c.get("day",1))
	var minute := int(c.get("calendar",{}).get("minute",480))
	var check_now:=evening.is_empty() or int(evening.get("interest_version",0))<3
	var busy_index := Activity.faceit_busy_index(c) if check_now else {}
	# Normalize the rating/cup ledger only when an eligible candidate needs
	# the cap. No state changes for uncapped or empty candidate selections.
	var aim_state: Dictionary = {}
	var public_field := _cup_public_field(c,evening) if not evening.is_empty() else -1.0
	var at:=int(evening.get("open",0))
	var opening:=_cup_terms(evening,at,true,entry_fee(evening)) if not evening.is_empty() else {}
	var choice_salt:="cup-choice/"+str(evening.get("id",""))
	var roster: Variant=c.get("faceit_players",[])
	# Only the evening opening asks for the entire filtered roster and then
	# sorts it by actual signup minute and ID. A bounded selection must keep
	# the random priority order, including its original tie behavior.
	var all_arrivals: bool=order_at_registration and not evening.is_empty() and roster is Array and count>=roster.size()
	var result: Array = []
	for p in roster:
		var id := str(p["id"])
		if id in excluded or Moderation.banned(c,id) or Injuries.blocked(p,day):
			continue
		# Rookie eligibility and rare pro/media exceptions are resolved by
		# cup_willingness; do not duplicate a hard filter in candidate selection.
		# Opening is only the moment the tournament becomes known. A player
		# currently in a match may still register later in the two-hour window.
		if check_now:
			if Activity.faceit_busy(c,id,busy_index) or Activity.dm_busy(c,id,day,minute) or Activity.aim_busy(p,day,minute) or not Activity.commitment(c,p,day,minute).is_empty(): continue
		if p.has("retired_day"): continue
		var group:=activity_group(c,p)
		var weight := _group_weight(c,p,true,day,first_prize,group)
		if weight<=0.0: continue
		if max_elo>0:
			if aim_state.is_empty(): aim_state=state(c)
			if _cup_rating_from_state(aim_state,p)>max_elo: continue
		if not evening.is_empty():
			var choice:=float(Activity.life_roll(p,day,choice_salt,10000))/10000.0
			if not choice<cup_willingness(c,p,evening,day,at,true,public_field,opening,group): continue
			# Once interested, all candidates compete for an arrival slot on
			# equal terms; don't apply the old pro penalty a second time.
			weight=1.0
		var draw := rng.randf()
		if all_arrivals:
			# Retain the exact old RNG consumption and all eligibility work.
			# The floating priority cannot affect the canonical signup order.
			result.append(id)
			continue
		var priority := -log(maxf(0.0000001,draw))/weight
		if evening.is_empty() and prefer_special and Special.is_identity(id) and Special.wants_cup(day):
			if not id in World.live_ids(c) and not Activity.dm_busy(c,id,day,minute):
				priority=-1.0
		candidates.append({"id":id,"priority":priority})
	if all_arrivals: return result
	candidates.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return float(a["priority"])<float(b["priority"]))
	for i in range(mini(count,candidates.size())):
		result.append(candidates[i]["id"])
	return result
