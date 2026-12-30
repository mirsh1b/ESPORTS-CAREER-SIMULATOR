extends RefCounted

const Legends=preload("res://scripts/grani/legends.gd")

# Settled human matches only. Store counters and first crossing receipts, never a copy of the replay.
const GOALS:={
	"ace":1,"quad":1,"triple_hs":1,"clutch":10,"last_three":1,
	"entry":100,"trade":50,"flash":25,"plant":25,"defuse":10,
	"AWP":100,"RIFLE":500,"SMG":100,"PISTOL":100,"pistol3":1,"flawless":1
}

static func _add(book: Dictionary,key: String,amount: int,stamp: Dictionary) -> void:
	var n:=int(book.totals.get(key,0))+amount
	book.totals[key]=n
	if n>=int(GOALS[key]) and not book.first.has(key):
		book.first[key]=stamp.duplicate()

static func record(c: Dictionary,result: Dictionary,source: String,me: int) -> void:
	if not source in ["FACEIT","AMATEUR","OFFICIAL","TRIAL"]: return
	var board: Array=result.scoreboard
	if board.size()!=10 or me<0 or me>=board.size() or board[me].get("id")!="you": return
	var side:=int(board[me].get("team",-1))
	if side not in [0,1]: return
	if not c.get("career_museum") is Dictionary: c["career_museum"]={}
	var m: Dictionary=c.career_museum
	var book: Dictionary=m.get("grani_rounds",{})
	if not book.has("first"): book["first"]={}
	if not book.has("totals"): book["totals"]={}
	var stamp:={"day":int(c.get("day",1)),"map":str(result.get("map","")),"source":source}
	if source=="FACEIT":
		var serial:=str(result.get("profile_match_id",""))
		if not serial.is_empty():
			if book.get("last_id","")==serial: return
			book["last_id"]=serial
		stamp["number"]=int(c.get("matches",0))
		var archive: Array=c.get("match_archive",[])
		if not archive.is_empty() and archive.back().get("number")==stamp.number:
			var row: Dictionary=archive.back()
			stamp["score"]=str(row.get("score",""))
			stamp["elo"]=int(row.get("elo",0))
			faceit_firsts(c,book,stamp,row,result)
	m["grani_rounds"]=book
	var entries:=0
	var snipes:=0
	var previous_triple:=false
	for round_data in result.rounds:
		if not round_data is Dictionary or not round_data.get("events") is Array: continue
		var rifle:=0
		var rifle_hs:=0
		var awp:=0
		var clutch_awp:=0
		var dead:={}
		var enemies:=5
		var allies:=5
		var last_against:=0
		var frags:=0
		var hs:=0
		var pistol:=0
		stamp["round"]=int(round_data.get("number",0))
		for event in round_data.events:
			if not event is Dictionary: continue
			var actor:=int(event.get("actor",-1))
			var kind:=str(event.get("type",""))
			if kind=="kill":
				var victim:=int(event.get("target",-1))
				if actor<0 or actor>=10 or victim<0 or victim>=10 or dead.has(victim): continue
				var enemy:=int(board[victim].get("team",-1))!=side
				if enemy: enemies-=1
				else: allies-=1
				if actor==me and enemy and not dead.has(me):
					frags+=1
					if dead.is_empty():
						entries+=1
						_add(book,"entry",1,stamp)
					if event.get("trade",false): _add(book,"trade",1,stamp)
					if event.get("headshot",false): hs+=1
					var weapon:=str(event.get("weapon",""))
					if weapon in ["AWP","PISTOL","RIFLE","SMG"]: _add(book,weapon,1,stamp)
					if weapon=="RIFLE":
						rifle+=1
						if event.get("headshot",false): rifle_hs+=1
					if weapon=="AWP":
						awp+=1
						if allies==1: clutch_awp+=1
					if weapon=="PISTOL": pistol+=1
				dead[victim]=true
				if allies==1 and not dead.has(me): last_against=maxi(last_against,enemies)
			elif actor==me:
				if kind in ["defuse","plant","flash","clutch"]: _add(book,kind,1,stamp)
				if kind=="clutch" and last_against>=3: _add(book,"last_three",1,stamp)
				if kind=="clutch" and last_against==5: Legends.award(book.first,"simple",stamp)
				if kind=="clutch" and last_against==3 and clutch_awp==3: Legends.award(book.first,"magic",stamp)
		if rifle>=4 and rifle_hs>=3: Legends.award(book.first,"rifle_quad",stamp)
		if previous_triple and awp>=3: Legends.award(book.first,"lightning",stamp)
		previous_triple=awp>=3
		snipes+=awp
		if frags>=5: _add(book,"ace",1,stamp)
		if frags>=4: _add(book,"quad",1,stamp)
		if hs>=3: _add(book,"triple_hs",1,stamp)
		if pistol>=3: _add(book,"pistol3",1,stamp)
		if enemies==0 and allies==5: _add(book,"flawless",1,stamp)
	stamp.erase("round")
	Legends.settle(c,book,result,me,stamp,entries,snipes)

# Preserve the result after it leaves the rolling match archive.
static func faceit_firsts(c: Dictionary,book: Dictionary,stamp: Dictionary,row: Dictionary,result: Dictionary) -> void:
	var totals: Dictionary=c.get("stats_totals",{})
	var elo:=int(c.get("elo",0))
	for goal in [3000,3500]:
		if elo>=goal and elo-int(row.get("delta",0))<goal and int(c.get("peak_elo",0))==elo:
			var key:="elo"+str(goal)
			if not book.first.has(key):
				var news: Dictionary=c.get("personal_news",{}).get("elo_crossings",{})
				var number:=int(news.get(str(goal),0))
				for item in c.get("match_archive",[]):
					if not item is Dictionary: continue
					var end:=int(item.get("elo",0))
					if number>0 and int(item.get("number",0))!=number: continue
					if end>=goal and end-int(item.get("delta",0))<goal:
						var first:={}
						for field in ["day","number","map","score","elo"]:
							if item.has(field): first[field]=item[field]
						book.first[key]=first
						break
	for milestone in [["wins",500],["matches",1000],["mvps",100],["kills",15000],["headshots",5000],["ct_wins",1000],["t_wins",1000]]:
		var field: String=milestone[0]
		var n:=int(c.get(field,0) if field in ["wins","matches"] else totals.get(field,0))
		var delta:=0
		match field:
			"matches": delta=1
			"wins": delta=int(bool(row.get("won",false)))
			"mvps": delta=int(int(result.get("mvp_index",-1))==0)
			"kills": delta=int(row.get("kills",0))
			"headshots": delta=int(result.scoreboard[0].get("headshots",0))
			_: delta=int(row.get("side_stats",{}).get(field,0))
		if n>=milestone[1] and n-delta<milestone[1] and not book.first.has(field):
			book.first[field]=stamp.duplicate()
	if int(row.get("kills",0))>=50 and not book.first.has("best_kills"):
		book.first["best_kills"]=stamp.duplicate()
	var map_key:=str(row.get("map",""))
	var wins:=int(c.get("map_stats",{}).get(map_key,{}).get("wins",0))
	if wins==250 and row.get("won",false) and not book.first.has(map_key):
		book.first[map_key]=stamp.duplicate()
