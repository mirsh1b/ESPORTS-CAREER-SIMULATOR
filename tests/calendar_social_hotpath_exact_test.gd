extends SceneTree

# Small fixture only: no world generation, calendar advancement, matches or
# personal save. Run against both revisions; the digest covers public results,
# entire fixture state, JSON encoding and the next values of the seeded RNG.
const Data=preload("res://scripts/game_data.gd")
const Rules=preload("res://scripts/faceit_rules.gd")
const Dialogue=preload("res://scripts/social_dialogue.gd")
const Aim=preload("res://scripts/aim_hub.gd")
var digest:=HashingContext.new()
var checks:=0

func _check(value: Variant) -> void:
	checks+=1
	digest.update(var_to_bytes(value))
	digest.update(JSON.stringify(value,"",false,true).to_utf8_buffer())

func _control(rows: Array) -> Array:
	var unique: Dictionary={}
	var clean: Array=[]
	for raw in rows:
		var id:=str(raw)
		if id.is_empty() or id=="you" or unique.has(id): continue
		unique[id]=true
		clean.append(id)
	clean.sort()
	return clean

func _friend_arrays() -> void:
	var typed: Array[String]=["npc_0003","npc_0002","npc_0002"]
	var typed_sorted: Array[String]=["npc_0001","npc_0003"]
	var frozen: Array=["A","B","ß","я","🧊"]
	frozen.make_read_only()
	var fixtures: Array=[[],["npc_0001"],typed,typed_sorted,frozen,["npc_0002","npc_0001","npc_0002","you","",5,"npc_alt_0103_2"],["A","B","a","b","é","ø","а","я"],["npc_0001","npc_00001"],["you","npc_0001"],[2,3], ["", "npc_0001"]]
	var rng:=RandomNumberGenerator.new()
	rng.seed=426276
	for n in 50:
		var mixed: Array=[]
		for k in rng.randi_range(0,30): mixed.append(["you", "", 5, "npc_alt_0103_1", "npc_%04d"%rng.randi_range(0,50)][rng.randi_range(0,4)])
		fixtures.append(mixed)
	for count in [10,100,300]:
		var rows: Array=[]
		for k in range(count): rows.append("npc_%06d" % (k*2))
		fixtures.append(rows)
	for source in fixtures:
		var c:=Data.fresh_career()
		var s:=Rules.social(c)
		s["friendship_v2"]=true
		s["friend_review_day"]=c.day
		s["friends"]=source
		var expected:=_control(source)
		var original: Array=source.duplicate()
		var actual: Array=Rules.social(c)["friends"]
		assert(actual==expected and source==original and not is_same(actual,source))
		assert(not actual.is_typed() and not actual.is_read_only())
		var published: Array=actual
		var again: Array=Rules.social(c)["friends"]
		assert(again==actual and not is_same(again,published))
		_check(c)
	_check(rng.state)
	print("HOTPATH_PROGRESS friend_arrays=",fixtures.size())

func _team_spells() -> void:
	for history in [[], [{"club":"A","joined_day":1,"left_day":-1}], [{"club":"A","joined_day":1,"left_day":3}], [{"club":"old","left_day":7},{"club":"A","joined_day":9,"left_day":-1}], [42], [{"club":"A","left_day":0.0}], [{"club":"A","left_day":"-1"}]]:
		for current in [false,true]:
			for club in ["A","B"]:
				var c:=Data.fresh_career()
				c.day=10
				var s:=Rules.social(c)
				var id:="npc_0001"
				s["friends"]=[id]
				s["team_friends"]=[id]
				var link:=Dialogue.new_friend_link(c,s,id,"TEAMMATE")
				var old_history: Array=history.duplicate(true)
				link["team_spells"]=old_history
				s["friend_links"][id]=link
				var original:=old_history.duplicate(true)
				var before:=link.duplicate(true)
				Dialogue.sync_team_status(c,s,id,current,club)
				assert(old_history==original,"Earlier history references must not be modified")
				var actual: Dictionary=s["friend_links"][id]
				if actual==before:
					assert(is_same(actual["team_spells"],old_history))
				elif actual["team_spells"]!=original:
					assert(not is_same(actual["team_spells"],old_history))
				_check(c)
				Dialogue.sync_team_status(c,s,id,current,club)
				_check(c)
	print("HOTPATH_PROGRESS team_histories=28")

func _aim_events() -> void:
	for mode in range(6):
		var c:=Data.fresh_career()
		c["calendar"]={"minute":600}
		match mode:
			1: c["aim_hub"]={"registration":{"status":"OPEN","roster":["you"]},"cup":{"status":"ACTIVE"}}
			2: c["aim_hub"]={"rating_version":1.0,"elo":-50,"peak":19,"npc_delta":{},"daily_cups":[]}
			3,4,5:
				var hub:=Aim.state(c)
				hub["daily_cup_day"]=1
				hub["daily_cups"]=[Aim._new_registration(c,1,1)]
				if mode==4 or mode==5:
					hub["cup"]={"status":"ACTIVE","stage":0,"capacity":2,"deadline":900,"deadline_stamp":900,"seed":14,"remaining":["you","npc_0700"],"mode":"RIFLE","results":[],"clocked":true,"awaiting_round":mode==5}
					if mode==5: c.calendar.minute=901
		for _poll in 3:
			var result:=Aim.daily_events(c)
			assert(result is Array and not result.is_empty())
			_check([c,result])
	print("HOTPATH_PROGRESS aim_event_fixtures=6")

func _initialize() -> void:
	seed(84621)
	digest.start(HashingContext.HASH_SHA256)
	_friend_arrays()
	_team_spells()
	_aim_events()
	_check([randi(),randi(),randi()])
	print("HOTPATH_PASS checks=",checks," sha256=",digest.finish().hex_encode())
	quit()
