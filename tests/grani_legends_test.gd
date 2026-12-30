extends SceneTree

const Data=preload("res://scripts/grani/data.gd")
const Rounds=preload("res://scripts/grani/rounds.gd")

func _round(n: int,weapon: String,count: int,alone:=0) -> Dictionary:
	var events:=[]
	if alone>0:
		for i in range(5,10-alone):
			events.append({"type":"kill","actor":1,"target":i})
		for i in range(1,5):
			events.append({"type":"kill","actor":9,"target":i})
	for i in count:
		events.append({"type":"kill","actor":0,"target":9-i,"weapon":weapon,"headshot":i<3})
	if alone>0: events.append({"type":"clutch","actor":0})
	return {"number":n,"events":events}

func _game(c: Dictionary,id: String,rounds: Array,won:=true,role:="RIFLER") -> void:
	var board:=[]
	for i in 10:
		board.append({"id":"you" if i==0 else str(i),"team":int(i>=5),"kills":35 if i==0 else 8,"deaths":4,"rating":2.0,"role":role})
	Rounds.record(c,{"scoreboard":board,"mvp_index":0,"won":won,"profile_match_id":id,"rounds":rounds,"map":"NUKE"},"FACEIT",0)

func _initialize() -> void:
	var c:={"day":189,"elo":3500,"development":{"player_start_day":100}}
	var rounds:=[_round(1,"RIFLE",4),_round(2,"AWP",3,3),_round(3,"RIFLE",5,5)]
	for i in 10: rounds.append(_round(i+4,"AWP",3))
	_game(c,"1",rounds)
	_game(c,"1",rounds)
	var book: Dictionary=c.career_museum.grani_rounds
	assert(book.dragon_streak==1 and book.first.magic.round==2 and book.first.simple.round==3)
	assert(book.first.lightning.round==5 and not book.first.has("lazy"))
	var data:=Data.new()
	data.collect(c)
	assert(not data.book.first.has("one_game"))
	_game(c,"2",rounds)
	c.day+=1
	_game(c,"3",rounds)
	assert(book.first.has("dragon") and not book.first.has("one_game"))
	c.day+=1
	var copy: Dictionary=JSON.parse_string(JSON.stringify(c))
	data.collect(copy)
	assert(data.cards.any(func(a):return a.id=="one_game" and a.done))
	_game(c,"4",[_round(1,"AWP",3,3)],false)
	assert(book.first.one_game.day==190)
	c.career_museum["unlocked"]={"WORLD_TOP20":{"day":200},"MAJOR":{"day":201}}
	c.day=201
	var old:=c.duplicate(true)
	data.collect(c)
	assert(c==old and data.secret_count==16 and data.cards.back().done)
	assert(data.cards.back().stamp.day==200)
	print("PASS: all 16 secrets, bonus, rollover, replay guard, save/load")
	var late:={"day":190,"elo":3500,"development":{"player_start_day":100},"career_museum":{"unlocked":{"MAJOR":{"day":100},"WORLD_TOP20":{"day":150},"FIRST_CONTRACT":{"day":80}}}}
	var wrong:=[_round(1,"AWP",3),_round(2,"PISTOL",3,3),_round(3,"AWP",3)]
	_game(late,"5",wrong)
	_game(late,"6",wrong,true,"AWP")
	_game(late,"7",wrong)
	data.collect(late)
	for key in ["king","academy","talent","lightning","magic","simple","dragon","rifle_quad","one_game"]:
		assert(not data.cards.any(func(a):return a.id==key and a.done),key)
	assert(not data.cards.back().done)
	print("PASS: missed deadlines, role change, wrong weapon, broken streak and prior Major")
	var legacy:={"day":220,"peak_elo":3520,"development":{"player_start_day":100},
		"career_museum":{"unlocked":{"FIRST_CONTRACT":{"day":210}},"grani_rounds":{"first":{
			"elo3000":{"day":188,"elo":3010},"elo3500":{"day":202,"elo":3510}}}}}
	data.collect(legacy)
	assert(data.secret_count==2)
	print("PASS: verified historical Elo crossings")
	quit()
