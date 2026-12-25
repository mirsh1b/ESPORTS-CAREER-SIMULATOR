extends SceneTree

const Market=preload("res://scripts/club_market.gd")
const Review=preload("res://scripts/club_scout_review.gd")
const Board=preload("res://scripts/club_scout_board.gd")
const POSITION={"role":"AWP","division":"T1","kind":"DEPTH","coverage":1}

func inspect_player(club: Dictionary,day: int,maps: Array,tag: String="VRS005") -> bool:
	var w:={"work":{},"day":day,"official":{"npc_prospect":maps}}
	var desk:=Board.transfer_round(w,club,POSITION)
	var result:=Board.transfer_ready(desk,w,tag,"npc_prospect",2)
	Board.publish(w,club)
	return result

func _initialize() -> void:
	var p:={"id":"npc_prospect","name":"npc_prospect","preferred_role":"AWP","skill":99.0,"role_skills":{"AWP":100.0},"elo":2588}
	var weak:=p.duplicate(true)
	weak.skill=10.0
	weak.role_skills.AWP=15.0
	var a:=Review.window({},100)
	var b:=Review.window({},100)
	assert(Review.grade(a,p,"AWP",2,"VRS005")==Review.grade(b,weak,"AWP",2,"VRS005"))
	assert(Market._find_candidate([weak],"AWP",2,0.0).get("id")=="npc_prospect")
	print("PASS hidden skills and emergency cover")
	var club: Dictionary={}
	var strong:=[[101,1.3,"AWP",0,0],[103,1.25,"AWP",0,0],[105,1.22,"AWP",0,0]]
	assert(not inspect_player(club,100,[]))
	var prior: Dictionary=JSON.parse_string(JSON.stringify(club))
	assert(not inspect_player({},107,strong))
	assert(not inspect_player(prior.duplicate(true),107,strong,"POL"))
	assert(not inspect_player(prior.duplicate(true),108,strong))
	assert(not inspect_player(prior.duplicate(true),107,[]))
	assert(not inspect_player(prior.duplicate(true),107,[strong[0],strong[0],strong[0]]))
	assert(not inspect_player(prior.duplicate(true),107,[strong[0],strong[1],[99,1.8,"AWP",0,0]]))
	assert(not inspect_player(prior.duplicate(true),107,[strong[0],strong[1],[105,1.8,"IGL",0,0]]))
	assert(not inspect_player(prior.duplicate(true),107,[[101,0.98,"AWP",0,0],[102,1.03,"AWP",0,0],[105,1.09,"AWP",0,0]]))
	assert(inspect_player(prior,107,strong))
	print("PASS transfer tracking, save reload, dates, role and division")
	quit()
