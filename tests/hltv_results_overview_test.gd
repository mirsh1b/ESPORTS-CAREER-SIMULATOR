extends SceneTree

# The archive can contain unlinked maps and an incomplete BO3. A text filter
# may hide the other maps of a series but must not change its official score.
const Board=preload("res://scripts/hltv_statistics/workspace.gd")
const Results=preload("res://scripts/hltv_statistics/results.gd")

class Host:
	extends Control
	var career:={"day":20,"pro_career":{"contract":{}}}

var checks:=0
var failed:=false

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failed=true
		push_error(what)

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var host:=Host.new()
	root.add_child(host)
	var board:=Board.new()
	host.add_child(board)
	board.size=Vector2(2020,1038)
	var records:Array=[]
	var games:Array=[]
	for i in 4:
		var map:String=["MIRAGE","NUKE","ANUBIS","INFERNO"][i]
		var score_a:=9 if i==1 else 13
		var score_b:=13 if i==1 else 8
		var roster:Array=[]
		for j in 10:
			roster.append(["p"+str(j),"Player"+str(j),int(j>=5),18,12,4,1622,8,13,1.12,"RIFLER"])
		records.append({"id":i+1,"day":15+i/3,"a":"NVP","b":"AUR","event":"IEM Cologne","tier":"T1",
			"map":map,"score_a":score_a,"score_b":score_b,"rounds":score_a+score_b,"rows":roster})
		if i<3:games.append({"map":map,"a":score_a,"b":score_b})
	var final:={"final":true,"day":15,"a":"NVP","b":"AUR","a_maps":2,"b_maps":1,"winner":"NVP","maps":games}
	var event:={"tier":"T1","name":"IEM Cologne","edition":2,"start":12,"teams":["NVP","AUR","VRX"],
		"matches":[final],"finished":true,"champion":"NVP"}
	host.career.tournaments={"events":[],"archive":[event]}
	host.career.pro_stats={"serial":4,"maps":records,"discarded":0}
	var original:=var_to_bytes(host.career)
	var opts:={"page":0,"view":"results","map":"","team":"","tier":"","days":0,"event":""}
	board.show_view(host,opts,records,"results",false,12)
	await process_frame
	await process_frame
	check(board.rows.size()==4,"Пропала карта без серии")
	check(board.find_child("HLTVMatch_4",true,false)!=null,"Нет отдельного протокола")
	opts.series_mode=true
	board.show_view(host,opts,records,"results",false,12)
	await process_frame
	check(board.rows.size()==1,"Карты финала не объединены или добавлена неподтверждённая серия")
	board.search.text_changed.emit("nuke")
	check(board.rows.size()==1 and int(board.rows[0].id)==2,"Не работает поиск внутри BO3")
	if not board.rows.is_empty():
		var shown:=Results.display(board,board.rows[0])
		check(shown.map=="BO3" and shown.score_a==2 and shown.score_b==1,"Поиск изменил итог серии")
	board.search.text_changed.emit("inferno")
	check(board.rows.is_empty() and board.find_child("ResultsEmpty",true,false)!=null,"Одиночная карта ошибочно вошла в серию")
	board.search.text_changed.emit("")
	check(board.rows.size()==1 and board.find_child("ResultsEmpty",true,false)==null,"Не восстановлен список")
	check(var_to_bytes(host.career)==original,"Просмотр изменил карьеру")
	var partial:={"valid":records.slice(1)}
	var cups:=Board.Cups.catalog(host.career,partial)
	var registry:=Results.Series.catalog(host.career,partial,cups)
	var known:Dictionary=registry.by_key.get(registry.result_keys.get(2,""),{})
	check(not known.is_empty() and known.present==2 and Results.Series.playable_maps(registry,known).is_empty(),"Неполная серия выдана за полную")
	print("HLTV_RESULTS ", "FAIL" if failed else "PASS"," checks=",checks)
	quit(1 if failed else 0)
