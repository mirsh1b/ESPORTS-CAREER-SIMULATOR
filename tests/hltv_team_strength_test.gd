extends SceneTree

const Strength=preload("res://scripts/hltv_teams/strength.gd")
const Attr=preload("res://scripts/player_attributes.gd")

func _player(ovr:float)->Dictionary:
	var stats:={}
	for key in Attr.MECHANICS+Attr.MENTAL: stats[key]=ovr
	return {"development":{"attributes":stats,"pro_game_xp":300.0},"elo":2501,
		"condition":{"form":55.0,"fatigue":0.0,"confidence":50.0}}

func _initialize()->void:
	var c:=_player(70.0)
	c.day=10
	c.calendar={"minute":600}
	var team:={}
	for id in ["a","b","c","d","sub"]:team[id]=_player(80.0)
	var ids:=["you","a","b","c","d"]
	var before:=team.duplicate(true)
	var saved:=c.duplicate(true)
	var base:=Strength.calculate(c,ids,team,"T3")
	assert(team==before and c==saved)
	assert(Strength.value(base,"ovr")=="78,0" and base.power==base.ovr)
	assert(Strength.calculate(c,["sub","a","b","c","d"],team,"T3").ovr==80.0)
	team.a.elo=4500
	assert(Strength.calculate(c,ids,team,"T3")==base)
	assert(Strength.calculate(c,ids.slice(0,4),team,"T3").is_empty())
	assert(Strength.calculate(c,["you","a","b","c","c"],team,"T3").is_empty())
	assert(Strength.value(Strength.calculate(c,["you","a","b","c","missing"],team,"T3"),"power")=="—")
	print("HLTV PASS: состав игрока, замена, независимость от ELO, неполные данные")
	c.condition.fatigue=50.0
	c.development.pro_game_xp=0.0
	var current:=Strength.calculate(c,ids,team,"T3")
	assert(current.ovr==base.ovr and is_equal_approx(current.adjusted_ovr,76.8))
	assert(is_equal_approx(current.power,snappedf((320.0+64.0*Strength.ProGame.multiplier(0.0,"T3"))/5.0,0.1)))
	assert(Strength.calculate(c,ids,team,"T1").power<current.power)
	c.condition.fatigue=0.0
	c.dynamic_career={"motivation":95.0}
	var motivated:=Strength.calculate(c,ids,team,"T3")
	assert(motivated.adjusted_ovr>base.ovr)
	c.condition.dm_warmup={"end":Strength.Form.dm_clock(c),"minutes":15,"combat":15}
	assert(Strength.calculate(c,ids,team,"T3").power>motivated.power)
	print("HLTV PASS: состояние, личная адаптация к тиру, мотивация, разминка")
	quit(0)
