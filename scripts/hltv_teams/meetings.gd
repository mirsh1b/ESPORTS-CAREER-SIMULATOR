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
var open_series:Callable
var open_all:Callable
var maximum:int

func setup(results:Array,map_action:Callable,limit:int=5,series_action:Callable=Callable(),all_action:Callable=Callable())->void:
	name="HLTVRecentMeetings"
	items=results
	open_map=map_action
	open_series=series_action
	open_all=all_action
	maximum=maxi(1,limit)
	if not resized.is_connected(_layout):resized.connect(_layout)
	_layout()

func _layout()->void:
	if size.x<100 or size.y<120:return
	K.wipe(self)
	var w:=size.x
	var h:=size.y
	var tight:=w<738.0
	K.block(self,0,0,w,h,K.CARD,K.LINE,14)
	var heading:=64.0 if h>=270 else 49.0
	K.icon(self,"clock",23,(heading-24)/2,24,K.SKY)
	K.txt(self,"Последние матчи",60,0,w-260,heading,29 if h>=270 else 20,K.WHITE,true)
	if open_all.is_valid():
		var more:=K.btn(self,"Открыть все встречи",w-243,(heading-40)/2,222,40,open_all,K.CLEAR,K.CLEAR,7,K.SELECTED)
		more.name="HLTVAllMeetings"
		more.accessibility_name=more.tooltip_text
		K.txt(more,"Все результаты",0,0,191,40,21,K.SKY,true,K.MID)
		K.icon(more,"arrow",193,10,20,K.SKY)
	if items.is_empty():
		K.txt(self,"Пока нет завершённых встреч",18,49,w-36,h-58,17,K.MUTED,false,K.MID)
		return
	var step:=minf(108,floorf((h-heading-3)/maximum))
	for i in mini(items.size(),maximum):
		var m:Dictionary=items[i]
		var y:=heading+i*step
		var tint:=K.GREEN if m.won else K.RED
		var result:="Победа" if m.won else "Поражение"
		var opponent:=Names.club_display_name(m.opponent)
		var recorded:String=Dates.date_text(m.day)+("  "+m.time if m.time!="—" else "")
		var tip:="%s · %s · %s\n%s: %s (%s по картам)"%[recorded,Meta.tier(m),m.event,opponent,result,m.score]
		var arrow_name:="HLTVMeetingSeries_"+str(m.id if int(m.id)>0 else i)
		var action:Callable
		var series_known:=open_series.is_valid() and not str(m.get("key","")).is_empty()
		if series_known:action=open_series.bind(str(m.key),arrow_name)
		elif int(m.id)>0 and open_map.is_valid():action=open_map.bind(int(m.id))
		var map_step:=62.0
		var map_count:=mini(m.games.size(),3)
		var map_x:=w-57.0-map_count*map_step
		var row_w:=w-64.0 if tight else map_x-23.0
		var height:=step-27.0 if tight else step-2.0
		K.block(self,13,y,w-26,1,K.LINE)
		var summary:=K.hit(self,tip,13,y+1,row_w,height,action)
		summary.disabled=not action.is_valid()
		summary.name="HLTVMeeting_"+str(m.id if int(m.id)>0 else i)
		summary.accessibility_name=tip
		if w>=1190 and m.has("a") and m.has("b"):
			var home:=str(m.b if m.opponent==m.a else m.a)
			var mid:=row_w*0.49
			var shown:=str(m.games[0].score) if m.games.size()==1 else str(m.score)
			K.txt(summary,Dates.date_text(m.day),10,0,142,height,18,K.MUTED)
			K.txt(summary,Names.club_display_name(home),150,0,mid-264,height,23,K.WHITE,true,K.END)
			K.pic(summary,K.crest(home,Art.logo(home)),mid-104,height/2-20,40,40)
			K.txt(summary,shown.replace(":"," : "),mid-61,0,122,height,27,K.WHITE,true,K.MID)
			K.pic(summary,K.crest(m.opponent,Art.logo(m.opponent)),mid+64,height/2-20,40,40)
			K.txt(summary,opponent,mid+116,0,row_w-mid-326,height,23,K.WHITE,true)
			K.txt(summary,m.event,row_w-202,0,156,height,19,K.MUTED)
			var result_mark:=K.block(summary,row_w-42,(height-34)/2,34,34,Color(tint,0.12),K.CLEAR,6)
			K.txt(result_mark,"В" if m.won else "П",0,0,34,34,18,tint,true,K.MID)
		else:
			var score_x:=row_w-(70.0 if tight else 194.0)
			K.txt(summary,Dates.date_text(m.day).left(5),5,0,96,height,19,K.MUTED)
			K.txt(summary,Meta.tier(m),101,0,35,height,15,Meta.tint(m),true,K.MID)
			var icon_size:=minf(29,height-5)
			K.pic(summary,K.crest(m.opponent,Art.logo(m.opponent)),142,(height-icon_size)*0.5,icon_size,icon_size)
			K.txt(summary,opponent,179,0,score_x-183,height,16,K.WHITE,true)
			K.txt(summary,m.score,score_x,0,66,height,20,tint,true,K.MID)
			if tight:
				K.txt(self,result,19,y+step-25,96,23,14,tint,true)
			else:
				K.txt(summary,result,score_x+69,0,124,height,18,tint,true)
		var arrow:=K.btn(self,tip+("\nОткрыть статистику серии" if series_known else "\nОткрыть последний протокол"),w-49,y+(step-35)*0.5,34,35,action,K.HIGH,K.LINE,6,K.SELECTED)
		arrow.name=arrow_name
		arrow.accessibility_name=("Статистика серии: " if series_known else "Последняя карта: ")+opponent
		arrow.disabled=not action.is_valid()
		K.icon(arrow,"chev",9,9,17,K.DIM if arrow.disabled else K.SKY)
		var chip_h:=24.0 if tight else 33.0
		for j in map_count:
			var game:Dictionary=m.games[j]
			var color:=K.GREEN if game.won else K.RED
			var known:=int(game.id)>0
			var label:="%s · %s %s"%[tip,str(game.map).capitalize(),game.score]
			label+="\nПротокол карты" if known else "\nПротокол не сохранился"
			var call_map:=open_map.bind(int(game.id)) if known and open_map.is_valid() else Callable()
			var x:=map_x+map_step*j
			var map_y:=y+step-chip_h-1.0 if tight else y+(step-chip_h)*0.5
			var button:=K.btn(self,label,x,map_y,58,chip_h,call_map,Color(color,0.11),K.CLEAR,6,K.HIGH)
			button.name="MeetingMap_"+str(game.id) if known else "MeetingMissing_%d_%d"%[i,j]
			button.disabled=not call_map.is_valid()
			button.accessibility_name=label
			K.txt(button,game.score,0,0,58,chip_h,14,color if known else K.MUTED,true,K.MID)
