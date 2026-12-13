extends SceneTree
# Pure date/archive tests, no live career or match simulation.
const Period=preload("res://scripts/hltv_statistics/profile_period.gd")
const Stats=preload("res://scripts/pro_stats.gd")
const Dossier=preload("res://scripts/identity_pro_dossier.gd")

func _initialize()->void:
	assert(Period.bounds({"history_days":7},100)==Vector2i(94,100))
	assert(Period.bounds({"history_days":30},100)==Vector2i(71,100))
	assert(Period.bounds({"history_days":90},100)==Vector2i(11,100))
	assert(Period.bounds({"history_days":90},4)==Vector2i(1,4))
	assert(Period.bounds({"history_days":-1,"history_start":8,"history_end":8},99)==Vector2i(8,8))
	assert(Period.bounds({},100)==Vector2i(1,100))
	assert(Period.bounds({},1,45)==Vector2i(1,45))
	assert(Period.read_date("01.12.2026",100)==1 and Period.read_date("10.03.2027",100)==100)
	assert(Period.read_date("29.02.2028",500)==456)
	for invalid in ["00.12.2026","30.11.2026","29.02.2027","31.02.2027","11.03.2027","-1.12.2026","12.13.2026","","abc"]:
		assert(Period.read_date(invalid,100)==0)
	print("HLTV profile preset bounds and input validation OK")
	var row:=["you","Demo",0,0,14,0,0,0,0,0.0,"ENTRY"]
	var legacy:={"id":1,"day":1,"tier":"T2","a":"A","b":"B","score_a":3,"score_b":16,"rounds":19,"map":"NUKE","rows":[row]}
	var overnight:=legacy.duplicate(true)
	overnight.merge({"id":2,"day":10,"ended_at":10*1440,"tier":"T1","person_evidence_version":1},true)
	overnight.rows[0][Stats.K]=20
	var cache:={"valid":[legacy,overnight]}
	var original:Array=cache.valid.duplicate(true)
	var career:={"annual_awards":{"honors":{"you":{"titles":2}}}}
	var dossier:=Dossier.career_context(career,"you")
	var played:=Period.timeline(cache,"you")
	assert(is_same(played,Period.timeline(cache,"you")))
	var first:=Period.window(played,Vector2i(1,1),dossier)
	assert(first.size()==1 and dossier.legacy_maps==1 and dossier.tiers.T2==1)
	assert(Stats.player_summary(first).kills==0 and Stats.player_summary(first).adr==0)
	assert(Stats.player_summary(Period.window(played,Vector2i(2,10),{})).is_empty())
	var last:=Period.window(played,Vector2i(11,11),dossier)
	assert(last.size()==1 and Stats.player_summary(last).kills==20)
	assert(dossier.verified_maps==1 and dossier.tiers.T1==1 and dossier.honors.titles==2)
	assert(cache.valid==original)
	print("HLTV profile period OK")
	quit()
