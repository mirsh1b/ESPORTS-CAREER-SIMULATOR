extends SceneTree

# Pure intent checks on fixed dictionaries. No career, queue or clock ticks.
const Activity=preload("res://scripts/npc_activity.gd")
const LFG=preload("res://scripts/underground_lfg.gd")
const Decisions=preload("res://scripts/npc_party_decisions.gd")
const TimePlan=preload("res://scripts/life_activity_time.gd")
const DAY:=12
const AT:=1005
const NOW:=(DAY-1)*1440+AT
var failures:=0
var checks:=0

func check(ok: bool,reason: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(reason)

func _initialize() -> void:
	var p:={"id":"fixture","npc_category":"STREAMER","life_rhythm_v2":{"day":DAY,"factors":{"FACEIT":1.0},"event":{}},"life_preferences":{"FACEIT":1.0}}
	var before:=p.duplicate(true)
	check(Activity.ranked_session_scale(p,1,AT)==1.0,"Keep day-one intent intact")
	check(Activity.ranked_session_scale(p,DAY,AT)==1.0,"Enough room for a full map")
	check(Activity.monthly_ladder_interest(p,"STREAMER",DAY,AT),"Fixture must opt into the ladder")
	# time_factor=0 disables the ordinary roll and isolates the ladder path.
	check(Activity._wants_ranked(p,DAY,AT,0.0),"Free ladder candidate")
	check(Activity._wants_ranked(p,DAY,AT,0.0) and p==before,"Repeatable, no save mutation")
	check(not Activity.monthly_ladder_interest(p,"STREAMER",DAY,795) and Activity._wants_ranked(p,DAY,795,0.12),"Ordinary solo offer with room to play")
	p["npc_activity"]={"training_plan_day":DAY,"training_plan_minute":800}
	check(not Activity._wants_ranked(p,DAY,795,0.12),"Solo intent before training")
	p=before.duplicate(true)
	check(Activity.ranked_preference(p,"GRINDER")>Activity.ranked_preference(p,"CASUAL"),"Competitive preference without a quota")
	var fresh:=LFG._rematch_chance(p,NOW,2,true)
	var base:=Decisions.continuation_chance(p,2,true)
	p["condition"]={"fatigue":55.0}
	var tired:=LFG._rematch_chance(p,NOW,2,true)
	check(tired<fresh and is_equal_approx(tired/fresh,Decisions.continuation_chance(p,2,true)/base),"Party fatigue must count only once")
	check(not Activity._wants_ranked(p,DAY,AT,0.0),"Ladder must not bypass fatigue")
	p["npc_activity"]={"last_end":NOW-240}
	check(Activity._wants_ranked(p,DAY,AT,0.0),"A real break restores interest")
	p["condition"]["fatigue"]=60
	check(LFG._rematch_chance(p,NOW,1,true,0.2)==0.0,"Trust must not bypass exhausted state")
	p=before.duplicate(true)
	p["life_preferences"]["FACEIT"]=0.05
	check(LFG._rematch_chance(p,NOW,2,true)<fresh and not Activity._wants_ranked(p,DAY,AT,0.0),"Personal interest affects both paths")
	p=before.duplicate(true)
	p["npc_activity"]={"training_plan_day":DAY,"training_plan_minute":AT+50,"aim_start":NOW+35,"aim_cup_start":NOW+31,"sleep_plan_start":NOW+24}
	check(Activity.ranked_free_minutes(p,DAY,AT)==24,"Next plan wins, no stacking")
	p["life_rhythm_v2"]["event"]={"start":AT+15,"end":AT+120}
	check(Activity.ranked_free_minutes(p,DAY,AT)==15,"Account for life events")
	p["life_intervals"]=[{"start":NOW-40,"end":NOW-1},{"start":NOW+6,"end":NOW+69}]
	check(Activity.ranked_free_minutes(p,DAY,AT)==6,"Ignore completed intervals")
	check(not Activity._wants_ranked(p,DAY,AT,0.0) and LFG._rematch_chance(p,NOW,2,true)<fresh,"Ladder and parties share a short time horizon")
	var low:=Activity.ranked_session_scale(p,DAY,AT)
	check(low>0.0 and low<1.0,"Short window is not a hard quota")
	p=before.duplicate(true)
	p["npc_activity"]={"until":NOW+78}
	check(LFG._rematch_chance(p,NOW,2,true)<fresh,"Re-evaluate against time after break")
	p=before.duplicate(true)
	p["npc_occupation"]="DOTA_PRO"
	p["performer_schedule_profile"]="DOTA_PRO"
	check(Activity.ranked_free_minutes(p,DAY,585)==15,"Allow for upcoming shift")
	check(Activity.ranked_preference(p,"T3")==1.0,"Club contract supersedes Dota occupation")
	p["npc_occupation"]="PERFORMER"
	p["npc_occupation_label_ru"]="Стример Dota 2"
	check(Activity.ranked_preference(p,"STREAMER")==0.65,"Legacy Dota streamer")
	p=before.duplicate(true)
	p["id"]="npc_7893"
	check(Activity.ranked_free_minutes(p,DAY,240)==11,"Previous night ends at 04:11")
	check(Activity.ranked_free_minutes(p,DAY,1439)==TimePlan.map_minutes(25),"Midnight does not end a night session")
	p["npc_activity"]={"sleep_plan_start":TimePlan.stamp(DAY+1,7)}
	check(Activity.ranked_free_minutes(p,DAY,1439)==8,"Absolute commitments across midnight")
	p=before.duplicate(true)
	p["matches"]=999
	p["elo"]=1
	p["npc_activity"]={"days":{"12":300},"weeks":{"1":900}}
	check(Activity._wants_ranked(p,DAY,AT,0.0),"No ELO or played-games quota")
	print("FACEIT session rhythm: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
