extends SceneTree
const Data = preload("res://scripts/game_data.gd")
const World = preload("res://scripts/faceit_world.gd")
const Aim = preload("res://scripts/aim_hub.gd")
const Attr = preload("res://scripts/player_attributes.gd")
const Stats = preload("res://scripts/profile_mode_stats.gd")

static func verify(c: Dictionary) -> Dictionary:
	var s := Aim.state(c)
	var h: Dictionary = c["world_prehistory"]["aim"]
	assert(s["prehistory"]["seed"]==h["seed"] and not s["prehistory"].has("maps"))
	var ratings := {}
	var matches := {}
	var wins := {}
	var peaks := {}
	var occupied := {}
	var daily := {}
	var rounds := 0
	var last_stamp := -2147483648
	assert(int(s["elo"])==0 and int(s["peak"])==0 and int(s["played"])==0 and s["history"].is_empty())
	assert(int(c["day"])==1 and int(c["elo"])==650 and int(c["matches"])==0)
	assert(int(h["first_day"])==1-Aim.PREHISTORY_DAYS and int(h["last_day"])==0)
	assert(int(h["match_count"])==h["maps"].size() and h["maps"].size()>0)
	for m in h["maps"]:
		var a := str(m["a"])
		var b := str(m["b"])
		var day := int(m["day"])
		var stamp := (day-1)*1440+int(m["minute"])
		assert(day>=int(h["first_day"]) and day<=0 and stamp>=last_stamp)
		last_stamp = stamp
		assert(a!=b and a!="you" and b!="you" and bool(m["ranked"]) and not m.has("money_stake"))
		assert(str(m["mode"]) in Aim.MODES)
		assert(maxi(int(m["our_score"]),int(m["enemy_score"]))==13)
		var score := [0,0]
		for side in m["rounds"]:
			assert(int(side) in [0,1])
			score[int(side)]+=1
		assert(score[0]==int(m["our_score"]) and score[1]==int(m["enemy_score"]))
		assert(bool(m["won"])==(int(m["our_score"])==13))
		rounds += m["rounds"].size()
		for id in [a,b]:
			assert(int(occupied.get(id,-2147483648))<=stamp)
			occupied[id] = stamp+15
			matches[id] = int(matches.get(id,0))+1
		var day_key := str(day)
		daily[day_key] = int(daily.get(day_key,0))+1
		assert(int(daily[day_key])<=Aim.archive_duel_limit(day))
		var ra := int(ratings.get(a,0))
		var rb := int(ratings.get(b,0))
		assert(int(m["a_before"])==ra and int(m["b_before"])==rb)
		var delta := roundi(32.0*(float(int(m["won"]))-1.0/(1.0+pow(10.0,float(rb-ra)/400.0))))
		ratings[a] = clampi(ra+delta,0,4000)
		ratings[b] = clampi(rb-delta,0,4000)
		assert(int(m["a_after"])==int(ratings[a]) and int(m["b_after"])==int(ratings[b]))
		assert(int(m["a_delta"])==int(ratings[a])-ra and int(m["b_delta"])==int(ratings[b])-rb)
		wins[a] = int(wins.get(a,0))+int(m["won"])
		wins[b] = int(wins.get(b,0))+int(not bool(m["won"]))
		peaks[a] = maxi(int(peaks.get(a,0)),int(ratings[a]))
		peaks[b] = maxi(int(peaks.get(b,0)),int(ratings[b]))
	assert(rounds==int(h["rounds"]))
	var inactive := 0
	var max_rating := 0
	var max_games := 0
	var sum_played := 0
	var group_counts := {}
	for p in c["faceit_players"]:
		var id := str(p["id"])
		var stat: Dictionary = s["npc_stats"].get(id,{})
		var count := int(matches.get(id,0))
		assert(Aim.rating(c,p)==int(ratings.get(id,0)))
		assert(int(stat.get("played",0))==count and int(stat.get("ranked_played",0))==count)
		assert(int(stat.get("wins",0))==int(wins.get(id,0)) and int(stat.get("losses",0))==count-int(wins.get(id,0)))
		assert(int(stat.get("peak",0))==int(peaks.get(id,0)))
		if count==0:
			inactive+=1
			assert(Aim.rating(c,p)==0)
		else:
			var group := Aim.activity_group(c,p)
			group_counts[group] = int(group_counts.get(group,0))+1
			assert(Stats.duels(c,p,365)["played"]==count,"Historical daily buckets double-counted or lost")
		max_rating = maxi(max_rating,Aim.rating(c,p))
		max_games = maxi(max_games,count)
		sum_played += count
	assert(sum_played==h["maps"].size()*2)
	assert(inactive>0 and inactive<c["faceit_players"].size() and max_games>1 and max_rating>0)
	var seen_unranked := false
	for row in Aim.ladder(c):
		if not bool(row["ranked"]): seen_unranked = true
		else: assert(not seen_unranked)
		if row["id"]=="you": assert(not bool(row["ranked"]) and int(row["elo"])==0)
	return {"seed":h["seed"],"matches":h["maps"].size(),"rounds":rounds,"participants":matches.size(),"inactive":inactive,"max_rating":max_rating,"max_games":max_games,"group_counts":group_counts}

static func verify_zero_start() -> void:
	var c := Data.fresh_career()
	var p := {"id":"probe","name":"Probe","elo":3500,"skill":90.0,"matches":999}
	assert(Aim.rating(c,p)==0 and Aim.state(c)["elo"]==0)
	Attr.ensure(p)["attributes"]["aim"] = 95.0
	assert(Aim.rating(c,p)==0,"Rating must never come from skills")
	var legacy := {"aim_hub":{"elo":1234,"peak":1250,"npc_delta":{"probe":99},"played":17}}
	var legacy_rating := Aim.rating(legacy,p)
	assert(Aim.state(legacy)["elo"]==1234 and Aim.state(legacy)["played"]==17 and Aim.rating(legacy,p)==legacy_rating and Aim.begin_prehistory(legacy,99).is_empty())
	var fixture := Data.fresh_career()
	var npc := {"id":"npc_0000","name":"Probe","elo":3000,"skill":80.0,"matches":0,"history":[]}
	fixture["faceit_players"] = [npc]
	var result := Aim.simulate(fixture,npc,"RIFLE",19)
	var seed := 19
	while bool(result["won"]):
		seed+=1
		result=Aim.simulate(fixture,npc,"RIFLE",seed)
	Aim._remember(fixture,result,true)
	assert(Aim.state(fixture)["elo"]==0 and Aim.rating(fixture,npc)==16 and Aim.state(fixture)["ranked_played"]==1)
	var old := Aim.rating(fixture,npc)
	Attr.ensure(npc)["attributes"]["aim"] = 100.0
	assert(Aim.rating(fixture,npc)==old)
	assert(Aim.state(fixture)["npc_stats"][npc["id"]]["ranked_played"]==1)

func _initialize() -> void:
	verify_zero_start()
	var c := Data.fresh_career()
	var start := Time.get_ticks_msec()
	World.ensure_world(c)
	var first := verify(c)
	first["elapsed_ms"] = Time.get_ticks_msec()-start
	print("CAREER 1 ",JSON.stringify(first))
	var restored: Dictionary = JSON.parse_string(JSON.stringify(c))
	World.ensure_world(restored)
	assert(restored["world_prehistory"]["aim"]["seed"]==c["world_prehistory"]["aim"]["seed"])
	var expected: Dictionary = JSON.parse_string(JSON.stringify(c["world_prehistory"]["aim"]))
	assert(restored["world_prehistory"]["aim"]==expected,"Save/load changed the stored AIM match archive")
	assert(Aim.begin_prehistory(restored,10).is_empty())
	assert(verify(restored)["matches"]==first["matches"])
	var independent := Data.fresh_career()
	start = Time.get_ticks_msec()
	World.ensure_world(independent)
	var second := verify(independent)
	second["elapsed_ms"] = Time.get_ticks_msec()-start
	print("CAREER 2 ",JSON.stringify(second))
	assert(first["seed"]!=second["seed"] and c["world_prehistory"]["aim"]["maps"]!=independent["world_prehistory"]["aim"]["maps"])
	print("PASS: replayed all Elo from zero; independent histories; preserved old saves; floor settlement; actual rounds and participation")
	quit()
