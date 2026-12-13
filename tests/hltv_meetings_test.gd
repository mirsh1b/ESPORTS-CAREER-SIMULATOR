extends SceneTree
# Static archive cases. The fixture never launches the world clock or a match.
const View=preload("res://scripts/hltv_teams/meetings.gd")

func _archive(maps:Array,discarded:int=0)->Dictionary:
	return {"archive":{"serial":maps.size()+discarded,"maps":maps,"discarded":discarded},"valid":maps}

func _initialize()->void:
	var first:={"day":5,"id":6,"a":"A","b":"B","tier":"T2","event":"Masters Cup","map":"NUKE","score_a":16,"score_b":7}
	var second:=first.duplicate()
	second.merge({"id":7,"a":"B","b":"A","map":"MIRAGE","score_a":11,"score_b":16},true)
	var final:={"day":5,"a":"A","b":"B","a_maps":2,"b_maps":0,"winner":"A","final":true}
	var cups:={"archive":[{"tier":"T2","matches":[final]}]}
	var cache:=_archive([first,second])
	var raw:Dictionary=cache.archive.duplicate(true)
	var a:=View.recent(cache,cups,"A")
	assert(a.size()==1 and a[0].won and a[0].score=="2:0" and a[0].id==7)
	assert(a[0].games.size()==2 and a[0].games[0].score=="16:7" and a[0].games[1].score=="16:11")
	var b:=View.recent(cache,cups,"B")
	assert(b.size()==1 and not b[0].won and b[0].score=="0:2")
	assert(is_same(a,View.recent(cache,cups,"A")) and raw==cache.archive)
	# Truncated BO3, incomplete final, unresolved tie and rolled-off boundary.
	assert(View.recent(_archive([first]),cups,"A").is_empty())
	assert(View.recent(_archive([first]),{"pending_series":[first]},"A").is_empty())
	assert(View.recent(_archive([first,second],1),cups,"A").is_empty())
	var level:=second.duplicate()
	level.merge({"score_a":16,"score_b":11},true)
	assert(View.recent(_archive([first,level]),{},"A").is_empty())
	var regular:=[first.duplicate(),second.duplicate()]
	for m in regular: m.event="OFFICIAL"
	assert(View.recent(_archive(regular),{},"A").size()==2)
	for m in regular: m.event="Unknown old cup"
	assert(View.recent(_archive(regular),{},"A").is_empty())
	for m in regular: m.series_id="same"
	assert(View.recent(_archive(regular),{},"A").size()==1)
	regular[1].series_id="another"
	assert(View.recent(_archive(regular),{},"A").size()==2)
	print("HLTV meetings: OK")
	quit()
