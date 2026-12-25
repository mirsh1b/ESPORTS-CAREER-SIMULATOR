extends SceneTree
# Pure recorded-stat projection: no simulated matches, world or saved files.
const Core=preload("res://scripts/stats_ui/faceit_core.gd")

func _initialize() -> void:
	var archive: Array=[]
	var deltas: Array=[21,-27,-34,26,-21,-19,-15,-24,-20,-25]
	var elo:=2258
	for i in deltas.size():
		elo+=int(deltas[i])
		archive.append({"number":i+1,"kills":16,"deaths":20,"assists":3,"adr":70.0,"rating":0.86,"elo":elo,"delta":deltas[i],"map":"MIRAGE","opponent":"Rival","score":"13:11" if deltas[i]>0 else "11:13","won":deltas[i]>0})
	var c: Dictionary={"elo":elo,"peak_elo":2640,"matches":507,"wins":280,"losses":227,"streak":-5,"match_archive":archive,"stats_totals":{"matches":507,"rounds":12550,"kills":9120,"deaths":8020,"headshots":2500,"rating_sum":537.42},"map_stats":{"MIRAGE":{"matches":240,"wins":132,"kills":500,"deaths":400}}}
	var before:=c.duplicate(true)
	var m:=Core.model(c)
	assert(c==before,"Stats projection must not write career data")
	assert(m.elo==2120 and m.peak==2640 and m.n==507)
	assert(m.recent.size()==10 and m.recent_wins==2 and m.change==-138)
	assert(m.elo_values.size()==10 and m.elo_values[-1]==2120)
	assert(m.recent_kills==160 and m.recent_deaths==200)
	assert(m.maps[0].matches==240 and m.maps[0].wr=="55.0%")
	var blank:=Core.model({})
	assert(blank.recent.is_empty() and blank.elo_values.is_empty() and blank.n==0 and blank.known==0)
	print("FACEIT stats core projection PASS")
	quit()
