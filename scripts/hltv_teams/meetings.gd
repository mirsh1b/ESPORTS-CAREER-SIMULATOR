extends Control
## Club results are fixtures, not a row per map. Keep references into the same
## validated, revision-bound archive as the roster. Never edit archived records.
const K=preload("res://scripts/hltv_teams/kit.gd")
const Period=preload("res://scripts/hltv_teams/roster_matches.gd")
const Meta=preload("res://scripts/hltv_statistics/map_meta.gd")
const Names=preload("res://scripts/game_data.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Dates=preload("res://scripts/career_calendar.gd")

static func _pair(m:Dictionary)->String:
	var a:=str(m.get("a",""))
	var b:=str(m.get("b",""))
	return "%s/%d/%s/%s"%[m.get("tier",""),m.get("day",0),a if a<b else b,b if a<b else a]

static func _cup_decisions(cups:Dictionary)->Dictionary:
	# Active and archived editions can overlap. A retained final is authoritative;
	# a lone map of a final still in progress must never look like a win.
	var result:={}
	for scope in ["events","archive"]:
		for event in Period._array(cups.get(scope)):
			if not event is Dictionary: continue
			for match_data in Period._array(event.get("matches")):
				if not match_data is Dictionary: continue
				var m:Dictionary=match_data.duplicate()
				m.tier=event.get("tier","")
				result[_pair(m)]=match_data
	for job in Period._array(cups.get("pending_series")):
		if job is Dictionary and not result.has(_pair(job)): result[_pair(job)]={}
	return result

static func recent(cache:Dictionary,cups:Dictionary,tag:String)->Array:
	if not cache.has("roster_fixtures"): cache.roster_fixtures=Period._index(cache)
	var index:Dictionary=cache.roster_fixtures
	if index.is_empty(): return []
	if not index.has("meetings"):
		index.meetings={}
		index.decisions=_cup_decisions(cups)
	if index.meetings.has(tag): return index.meetings[tag]
	var cutoff:=maxi(index.cutoff,index.uncertain.get(tag,0))
	var groups:={}
	for m in index.clubs.get(tag,[]):
		if int(m.day)<=cutoff: continue
		var key:=Period._fixture(m,0 if m.a==tag else 1)
		if not groups.has(key):groups[key]=[]
		groups[key].append(m)
	var matches:=[]
	for key in groups:
		var group:Array=groups[key]
		if key.begins_with("legacy:") and group.size()>1:continue
		group.sort_custom(Meta.latest_first)
		var m:Dictionary=group[0]
		var rival:=str(m.b if m.a==tag else m.a)
		var won:=0
		var lost:=0
		var games:=[]
		for part in group:
			if str(part.b if part.a==tag else part.a)!=rival:continue
			var own:=int(part.score_a if part.a==tag else part.score_b)
			var other:=int(part.score_b if part.a==tag else part.score_a)
			if own==other:continue
			won+=int(own>other)
			lost+=int(own<other)
			games.push_front({"id":part.id,"map":part.map,"score":"%d:%d"%[own,other],"won":own>other})
		if games.size()!=group.size() or won==lost:continue
		var required:=int(m.get("best_of",1))/2+1
		if maxi(won,lost)<required: continue
		var pair:=_pair(m)
		if m.event in Period.Cups.TITLES and index.decisions.has(pair):
			var recorded:Dictionary=index.decisions[pair]
			if recorded.is_empty() or recorded.get("forfeit",false):continue
			if recorded.get("winner","")!=(tag if won>lost else rival): continue
			if won!=int(recorded.get("a_maps" if recorded.a==tag else "b_maps",-1)) or lost!=int(recorded.get("b_maps" if recorded.a==tag else "a_maps",-1)):continue
		matches.append({"id":int(m.id),"day":Meta.end_day(m),"time":Meta.time_text(m),"map":m.map,
			"tier":Meta.tier(m),"event":m.event,"opponent":rival,"won":won>lost,"games":games,
			"score":"%d:%d"%[won,lost],"last":m})
	matches.sort_custom(func(a,b):return Meta.latest_first(a.last,b.last))
	index.meetings[tag]=matches.slice(0,5)
	return index.meetings[tag]

var items:Array
var open_map:Callable
var maximum:int

func setup(results:Array,action:Callable,limit:int=5)->void:
	name="HLTVRecentMeetings"
	items=results
	open_map=action
	maximum=limit
	resized.connect(_layout)
	_layout()

func _layout()->void:
	if size.x<100 or size.y<120:return
	K.wipe(self)
	var w:=size.x
	var h:=size.y
	K.block(self,0,0,w,h,K.CARD,K.LINE,14)
	K.txt(self,"Последние встречи",24,0,w-260,52,22,K.WHITE,true)
	K.txt(self,"Счёт по картам",w-237,0,208,52,16,K.MUTED,false,K.END)
	if items.is_empty():
		K.txt(self,"Пока нет завершённых встреч",24,52,w-48,h-64,18,K.MUTED,false,K.MID)
		return
	var step:=minf(78,floorf((h-62)/maximum))
	for i in mini(items.size(),maximum):
		var m:Dictionary=items[i]
		var y:=52.0+i*step
		var tint:=K.GREEN if m.won else K.RED
		var result:="Победа" if m.won else "Поражение"
		var opponent:=Names.club_display_name(m.opponent)
		var recorded:String=Dates.date_text(m.day)+("  "+m.time if m.time!="—" else "")
		var tip:="%s · %s · %s\n%s: %s (%s по картам)"%[recorded,m.tier,m.event,opponent,result,m.score]
		K.block(self,18,y,w-36,1,K.LINE)
		var jump:=K.hit(self,tip+"\nОткрыть последнюю карту",16,y+1,w-251,step-1,open_map.bind(int(m.id)))
		jump.name="HLTVMeeting_"+str(m.id)
		K.txt(jump,Dates.date_text(m.day),8,0,105,step-1,16,K.MUTED)
		K.txt(jump,m.tier,120,0,41,step-1,17,Meta.tint(m),true,K.MID)
		K.pic(jump,Art.logo(m.opponent),177,(step-31)*0.5,31,31)
		K.txt(jump,opponent,222,0,w-644,step-1,18,K.WHITE,true)
		K.txt(jump,m.score,w-429,0,66,step-1,20,tint,true,K.MID)
		K.txt(jump,result,w-355,0,116,step-1,16,tint,true)
		for j in mini(m.games.size(),3):
			var game:Dictionary=m.games[j]
			var color:=K.GREEN if game.won else K.RED
			var label:="%s\n%s   %s   ·   Открыть протокол"%[tip,str(game.map).capitalize(),game.score]
			var button:=K.btn(self,label,w-222+63*j,y+(step-33)*0.5,59,33,open_map.bind(int(game.id)),Color(color,0.10),K.CLEAR,6,K.HIGH)
			button.name="MeetingMap_"+str(game.id)
			K.txt(button,game.score,0,0,59,33,15,color,true,K.MID)
		K.icon(self,"chev",w-36,y+(step-18)*0.5,18,K.DIM)
