extends RefCounted

const SceneKit=preload("res://scripts/hltv_scene_ui/kit.gd")
const LevelBadge=preload("res://scripts/faceit_level_badge.gd")
const K=preload("res://scripts/open_circuit_stats/kit.gd")
const ClubBadge=preload("res://scripts/professional_club_badge.gd")
const ClubNames=preload("res://scripts/game_data.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Format=preload("res://scripts/match_score_rules.gd")
const Broadcast=preload("res://scripts/matchroom_broadcast.gd")
const Outcome=preload("res://scripts/match_round_outcome.gd")
const RU=preload("res://scripts/interface/ru.gd").RU
const ScoreFont=preload("res://assets/ui/title_arena/fonts/barlow/BarlowCondensed_700Bold_Italic.ttf")
const RED:=Color("#ff9090")
const CENTER:=HORIZONTAL_ALIGNMENT_CENTER
const EXPAND:=Control.SIZE_EXPAND_FILL
const SHRINK:=Control.SIZE_SHRINK_CENTER

static func build(ui,parent: Control,session: Dictionary,stage: String="LIVE") -> void:
	_render(ui,parent,session,stage)

static func refresh(ui,parent: Control,session: Dictionary,stage: String="LIVE") -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
	_render(ui,parent,session,stage)

static func _bare(link: Button,px: int,ink: Color) -> void:
	link.custom_minimum_size=Vector2(0,px+8)
	link.size_flags_horizontal=EXPAND
	link.size_flags_vertical=SHRINK
	link.clip_text=true
	link.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	link.add_theme_font_override("font",K.FontBold)
	link.add_theme_font_size_override("font_size",px)
	for state in ["font_color","font_disabled_color","font_focus_color","font_hover_color","font_pressed_color"]:
		link.add_theme_color_override(state,ink)
	K.bare(link,Color.TRANSPARENT,ink)
	link.add_theme_stylebox_override("disabled",StyleBoxEmpty.new())

static func _player(ui,parent: Control,p: Dictionary,id: String,px: int,avatar: int,ink: Color) -> Button:
	var key:=str(p.get("id",""))
	var nick:=str(p.get("name","Игрок"))
	var link: Button=ui._profile_button(key,nick,avatar,0)
	link.name=id+key
	_bare(link,px,ink)
	link.add_theme_constant_override("h_separation",10)
	link.custom_minimum_size.y=avatar
	parent.add_child(link)
	return link

static func _mark(line: Control,team: Dictionary,side: int,px: int,tint: Color) -> void:
	var tag:=str(team.get("tag",""))
	if tag.is_empty():
		K.icon(line,"A" if side==0 else "B",px,tint)
	else:
		var logo:=Art.view(Art.logo(tag),Vector2(px,px))
		logo.size_flags_vertical=SHRINK
		line.add_child(logo)

static func _team_title(ui,parent: Control,team: Dictionary,tint: Color,px: int,right: bool=false) -> void:
	var tag:=str(team.get("tag",""))
	var title:=str(team.get("name",tag))
	var align:=HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	if tag.is_empty():
		K.txt(parent,title,px,tint,true,true,0,align)
		return
	var link: Button=ui._button(ClubNames.club_display_name(title),Callable(ui,"_open_club_page").bind(tag),false)
	_bare(link,px,tint)
	link.alignment=align
	link.disabled=ui.match_busy or ui.activity_busy or ui.planner_running or ui.role_selecting or ui.room_open or ui.dm_waiting
	link.tooltip_text="Страница команды откроется после завершения активной операции" if link.disabled else title+" · Открыть страницу команды"
	parent.add_child(link)

static func _identity(ui,line: Control,team: Dictionary,side: int,ours: bool,ct: bool,compact: bool) -> void:
	var block:=K.row(line,18)
	block.size_flags_vertical=SHRINK
	var size:=68 if compact else 90
	var tint:=Broadcast.AWAY if ct else Broadcast.HOME
	if side==1: _mark(block,team,side,size,tint)
	var info:=K.column(block,7)
	info.size_flags_vertical=SHRINK
	_team_title(ui,info,team,tint,24 if compact else 34,side==0)
	var label:="ВАША КОМАНДА" if ours else "СОПЕРНИК"
	var sub:=K.txt(info,label+"    /    "+("CT  ·  ЗАЩИТА" if ct else "T  ·  АТАКА"),14 if compact else 17,K.MID,true)
	sub.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT if side==0 else HORIZONTAL_ALIGNMENT_LEFT
	if side==0: _mark(block,team,side,size,tint)

static func _hero(ui,parent: Control,session: Dictionary,result: Dictionary,stage: String,ct: bool,compact: bool) -> void:
	var banner:=K.panel(parent,K.PANEL)
	banner.name="ProBroadcastHero"
	banner.clip_contents=true
	var map_name:=str(session.get("map",result.get("map",""))).to_upper()
	if Art.MAP_PHOTOS.has(map_name):
		var bg:=TextureRect.new()
		bg.texture=Art.map_art(map_name)
		bg.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
		banner.add_child(bg)
	var colors:=PackedColorArray([Color("#612b15ad"),Color("#291e1ed0"),Color("#08111ee6"),Color("#102636d0"),Color("#104761ba")])
	if ct: colors.reverse()
	K.gradient(banner,colors,[0,.24,.5,.76,1])
	var line:=K.row(K.margin(banner,24,14),16)
	var own:=int(session.get("human_side",0))
	_identity(ui,line,_team_data(result,session,0),0,own==0,ct,compact)
	var center:=K.column(line,-2)
	center.size_flags_horizontal=SHRINK
	center.custom_minimum_size.x=238 if compact else 320
	var round_no:=_round_number(result,stage)
	var phase:="РАУНД %02d"%round_no
	var ink:=K.GOLD
	match stage:
		"PRE-MATCH":
			phase="ДО НАЧАЛА МАТЧА"
		"FINAL":
			var won: bool=bool(result.won)==(own==0)
			phase="ПОБЕДА" if won else "ПОРАЖЕНИЕ"
			if int(session.get("best_of",1))>1: phase+=" НА КАРТЕ"
			ink=K.LIME if won else RED
		_:
			if stage.begins_with("HALFTIME"): phase="СМЕНА СТОРОН"
			elif stage.begins_with("OVERTIME"):
				phase="ОВЕРТАЙМ"
				if result.rounds.size()>Format.regulation(Format.version_of(result)): phase+="  /  СМЕНА СТОРОН"
			elif round_no>Format.regulation(Format.version_of(result)): phase="ОТ   /   "+phase
	K.txt(center,phase,18,ink,true,false,0,CENTER)
	var score:=K.txt(center,"%d  :  %d"%[result.our_score,result.enemy_score],84 if compact else 100,K.FG,true,false,0,CENTER)
	score.name="ProLiveScore"
	score.add_theme_font_override("font",ScoreFont)
	score.add_theme_color_override("font_shadow_color",Color("#00000080"))
	score.add_theme_constant_override("shadow_offset_y",3)
	K.txt(center,map_name+"   /   "+Format.label(Format.version_of(result)),18,K.FG,true,false,0,CENTER)
	_identity(ui,line,_team_data(result,session,1),1,own==1,not ct,compact)

static func _event_totals(result: Dictionary) -> Dictionary:
	var board: Array=result.get("scoreboard",[])
	var clutches: Array=[]
	var flashes: Array=[]
	clutches.resize(board.size())
	flashes.resize(board.size())
	clutches.fill(0)
	flashes.fill(0)
	for raw_round in result.get("rounds",[]):
		if not raw_round is Dictionary: continue
		for raw_event in raw_round.get("events",[]):
			if not raw_event is Dictionary: continue
			var actor:=int(raw_event.get("actor",-1))
			if actor<0 or actor>=board.size(): continue
			match str(raw_event.get("type","")):
				"clutch": clutches[actor]+=1
				"flash": flashes[actor]+=1
	return {"clutches":clutches,"flashes":flashes}

static func _team_data(result: Dictionary,session: Dictionary,side: int) -> Dictionary:
	var key: String="0" if side==0 else "1"
	var meta: Dictionary=session.get("team_meta",result.get("team_meta",{})).get(key,{})
	if meta.is_empty():
		var roster: Array=result.get("lobby",{}).get("ours" if side==0 else "theirs",[])
		var tag:=str(roster[0].get("team_tag",roster[0].get("club_tag",""))) if not roster.is_empty() else ""
		return {"tag":tag,"name":tag if not tag.is_empty() else ("Команда A" if side==0 else "Команда B")}
	return meta

static func _round_number(result: Dictionary,stage: String) -> int:
	# Club fixtures announce a round before play and repeat its number after play.
	if stage.begins_with("LIVE · ROUND "): return int(stage.get_slice("ROUND ",1))
	var completed:=int(result.rounds.size())
	if stage.begins_with("HALFTIME") or stage.begins_with("OVERTIME"): return completed+1
	return maxi(1,completed)

static func _team_zero_is_ct(result: Dictionary,session: Dictionary,stage: String) -> bool:
	var rounds: Array=result.get("rounds",[])
	var index:=_round_number(result,stage)-1
	if index>=0 and index<rounds.size():
		var recorded:=str(rounds[index].get("side",""))
		if recorded in ["CT","T"]: return recorded=="CT"
	var simulator: Variant=session.get("simulator",null)
	var starts_ct:=bool(simulator.starts_ct) if simulator!=null else false
	return Format.ct_side(starts_ct,maxi(0,index),Format.version_of(result))

static func _side_caption(team_zero_ct: bool,side: int) -> String:
	var team_is_ct:=team_zero_ct if side==0 else not team_zero_ct
	return "CT · ЗАЩИТА" if team_is_ct else "T · АТАКА"

static func _role_name(player: Dictionary) -> String:
	var key:=str(player.get("role","ИГРОК"))
	return str(RU.get(key,key))

static func _player_role_caption(player: Dictionary) -> String:
	var role:=_role_name(player)
	return role+"  ·  OVR "+str(int(player.get("ovr",0))) if str(player.get("id",""))=="you" else role

# History keeps the winning side of each round even when the teams switch.
static func _timeline(parent: Control,result: Dictionary,width: float) -> void:
	var rounds: Array=result.rounds
	var half:=Format.half(Format.version_of(result))
	var box:=K.column(parent,6)
	box.name="ProLiveTimeline"
	var n:=0
	var pair: HBoxContainer
	while n<maxi(half*2,rounds.size()):
		var ot:=n>=half*2
		var length:=3 if ot else half
		if n==0 or n==half*2 or width<1350 or (ot and (n-half*2)%24==0):
			pair=K.row(box,12)
		var row:=K.row(pair,4)
		if ot:
			K.txt(row,"ОТ %d"%(1+int((n-2*half)/6.0)),14,K.GOLD,true)
		for j in length:
			var i:=n+j
			var played:=i<rounds.size()
			var entry: Dictionary=rounds[i] if played else {}
			var tint:=Broadcast.round_tint(entry,played)
			var tile:=K.panel(row,Color("#111c2a").blend(Color(tint,0.18 if played else 0.02)))
			var col:=K.column(tile,2)
			K.rule(col,tint if played else K.EDGE,4)
			var num:=K.txt(col,"%02d"%(i+1),14,tint if played else Color("#768699"),true,false,0,CENTER)
			num.custom_minimum_size.y=22
			if played:
				var scores:="%d:%d"%[entry.our_score,entry.enemy_score]
				K.txt(col,scores,16,K.FG,true,false,0,CENTER).custom_minimum_size.y=25
				var outcome:=Outcome.read(entry)
				tile.tooltip_text="Раунд %d   ·   %s   ·   %s   ·   %s"%[i+1,scores,outcome.side,outcome.caption]
			else:
				K.txt(col,"·",16,Color("#536174"),true,false,0,CENTER).custom_minimum_size.y=25
		n+=length

const STATS:=[
	["K / D / A","Убийства / смерти / ассисты",120],
	["ADR","Средний урон за раунд",72],
	["KAST","Раунды с убийством, ассистом, выживанием или разменом",78],
	["HS","Доля убийств в голову",70],
	["OP","Первые дуэли, победы и поражения",58],
	["CL","Выигранные клатчи",44],
	["RTG","Рейтинг игрока",76]
]

static func _fields(line: Control,values: Array,compact: bool,leader: bool=false) -> void:
	var heading:=values.is_empty()
	for i in STATS.size():
		var spec: Array=STATS[i]
		var w:=int(spec[2]) if not compact else roundi(int(spec[2])*0.81)
		var text:=str(spec[0] if heading else values[i])
		var ink:=K.MUTED if heading else (K.FG if i==0 else K.MID)
		var px:=15 if heading else (16 if compact else 19)
		if i==6 and not heading and text!="—":
			var rating:=float(text)
			ink=K.LIME if rating>=1.15 else RED if rating<0.85 else K.FG
			var badge:=K.panel(line,Color(ink,0.11 if ink!=K.FG else 0.045))
			badge.custom_minimum_size.x=w
			badge.size_flags_horizontal=Control.SIZE_FILL
			badge.size_flags_vertical=SHRINK
			var content:=K.row(K.margin(badge,0,5),4)
			content.alignment=BoxContainer.ALIGNMENT_CENTER
			if leader: K.icon(content,"star",14,K.GOLD)
			K.txt(content,text,px,ink,true)
		else:
			var label:=K.txt(line,text,px,ink,heading or i==0,false,w,CENTER)
			if heading:
				label.tooltip_text=spec[1]
				label.mouse_filter=Control.MOUSE_FILTER_PASS

static func _numbers(p: Dictionary,count: int,clutch: int) -> Array:
	if count==0: return ["—","—","—","—","—","—","—"]
	var kills:=int(p.get("kills",0))
	return [
		"%d / %d / %d"%[kills,int(p.get("deaths",0)),int(p.get("assists",0))],
		"%.1f"%(float(p.get("damage",0))/count),
		"%.0f%%"%(100.0*float(p.get("kas",0))/count),
		"%.0f%%"%(100.0*float(p.get("headshots",0))/kills) if kills>0 else "—",
		"%d:%d"%[int(p.get("opening_win",0)),int(p.get("opening_loss",0))],
		str(clutch),"%.2f"%float(p.get("rating",0))
	]

# Keep original scoreboard indices for clutches, MVP and round events.
static func _team_order(board: Array,side: int) -> Array:
	var first:=side*5
	var order:=range(first,mini(first+5,board.size()))
	order.sort_custom(func(i: int,j: int) -> bool:
		var a: Dictionary=board[i]
		var b: Dictionary=board[j]
		for key in ["kills","damage","deaths","assists"]:
			var av:=int(a.get(key,0))
			var bv:=int(b.get(key,0))
			if av!=bv: return av<bv if key=="deaths" else av>bv
		return i<j)
	return order

static func _role_and_rank(ui,row: Control,identity: Control,player: Dictionary,compact: bool) -> void:
	var info: BoxContainer=K.row(identity,6) if compact else K.column(row,1)
	if not compact:
		info.custom_minimum_size.x=172
		info.size_flags_horizontal=Control.SIZE_FILL
		info.size_flags_vertical=SHRINK
	var role:=K.txt(info,_player_role_caption(player),14 if compact else 15,K.MID,true,compact)
	role.name="ProLiveRoleCaption"
	var rank:=K.row(info,5)
	rank.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	var elo:=SceneKit.faceit_elo(ui,str(player.get("id","")))
	if elo>=100:
		rank.add_child(LevelBadge.make(elo,true,22 if compact else 26,0,LevelBadge.COMPACT_MATCH_SIZE))
	var points:=K.txt(rank,"%d ELO"%elo if elo>=100 else "FACEIT —",14 if compact else 16,K.FG if elo>=100 else K.MUTED,true)
	points.name="ProLiveElo"

static func _team_card(ui,parent: Control,result: Dictionary,session: Dictionary,side: int,stage: String,totals: Dictionary,team_zero_ct: bool,compact: bool=false) -> void:
	var team:=_team_data(result,session,side)
	var tint:=Broadcast.team_tint(side,team_zero_ct)
	var tag:=str(team.get("tag",""))
	var box:=K.column(parent,0)
	box.name="ProLiveTeamHome" if side==0 else "ProLiveTeamAway"
	K.rule(box,tint,3)
	var header:=K.panel(box,K.PANEL.blend(Color(tint,.08)))
	var top:=K.row(K.margin(header,16,0),12)
	top.custom_minimum_size.y=58
	_mark(top,team,side,34,tint)
	_team_title(ui,top,team,tint,22)
	if session.get("human_side",-1)==side:
		K.txt(top,"ВЫ",15,K.LIME,true)
	K.txt(top,_side_caption(team_zero_ct,side),15,K.MID,true)
	var heading:=K.row(K.margin(K.panel(box,Color("#101a28")),15,0),2)
	heading.custom_minimum_size.y=39
	K.txt(heading,"ИГРОК",15,K.MUTED,true,true)
	if not compact: K.txt(heading,"РОЛЬ",15,K.MUTED,true,false,172)
	_fields(heading,[],compact)
	var board: Array=result.scoreboard
	var count: int=result.rounds.size()
	var first:=side*5
	var last:=mini(first+5,board.size())
	var leader:=-1
	if count>0:
		for i in range(first,last):
			if leader<0 or float(board[i].get("rating",0))>float(board[leader].get("rating",0)): leader=i
	var order:=_team_order(board,side)
	for rank in range(order.size()):
		var i: int=order[rank]
		var player: Dictionary=board[i]
		var own: bool=player.get("id","")=="you"
		var fill:=Color("#173438") if own else K.ROW if rank%2==0 else K.ROW_ALT
		var row:=K.row(K.margin(K.panel(box,fill),15,0),2)
		row.custom_minimum_size.y=60
		var identity:=K.column(row,0)
		identity.size_flags_vertical=SHRINK
		var ink:=K.LIME if own else K.FG
		var link:=_player(ui,identity,player,"ProLivePlayer_",17 if compact else 20,34 if compact else 44,ink)
		if not tag.is_empty(): ClubBadge.attach(ui,link,tag,ClubBadge.INLINE_SIZE,true)
		_role_and_rank(ui,row,identity,player,compact)
		var best: bool=i==leader if stage!="FINAL" else i==int(result.get("mvp_index",-1))
		_fields(row,_numbers(player,count,int(totals.clutches[i])),compact,best)

static func _round_reason(reason: String) -> String:
	match reason:
		"DEFUSE": return "Бомба обезврежена"
		"BOMB EXPLODED": return "Взрыв бомбы"
		"ELIMINATION": return "Соперники устранены"
		"TIME EXPIRED": return "Время истекло"
	return ""

const ACTIONS:={"kill":"Убийство","flash":"Флеш-ассист","grenade":"Граната","assist":"Ассист","clutch":"Клатч"}
const WEAPONS:={"RIFLE":"Винтовка","PISTOL":"Пистолет","AWP":"AWP","SMG":"ПП"}

# The simulator records a weapon class, not a particular skin or model.
const SILHOUETTES:={
	"RIFLE":"M1 11h13l6-3h12V6h3v2h17V6h2v3h15v3H56l-2 2H40l5 8-7 3-5-10h-5l-3 9-6-1 3-9h-5L2 20z",
	"AWP":"M1 12h18l4-3h20l5 2h30v2H52l-6 2H35v5h-7v-5h-4l-3 7-5-1 1-6-16 5z M19 3h7v1h10l6-2v6l-6-2H26v2h-7z",
	"PISTOL":"M22 5h37v7H43l-2 6h-8l-2 7H20l5-13h-3z M34 12l-1 4h6l1-4z",
	"SMG":"M9 10h14V7h10V5h4v2h19v3h14v4H53l2 9h-6l-3-9H33l-3 10h-7l3-10h-3v-2H12v7H9z"
}
static var _weapons: Dictionary={}

static func _event_action(line: Control,event: Dictionary) -> void:
	var kind:=str(event.type)
	var key:=str(event.get("weapon",""))
	var hs:=bool(event.get("headshot",false))
	var trade:=bool(event.get("trade",false))
	var body:=K.row(line,7)
	body.custom_minimum_size.x=168
	body.size_flags_horizontal=Control.SIZE_FILL
	body.alignment=BoxContainer.ALIGNMENT_CENTER
	if trade: K.txt(body,"Размен",14,K.LIME,true)
	if kind=="kill" and SILHOUETTES.has(key):
		if not _weapons.has(key):
			var image:=Image.new()
			var svg:='<svg xmlns="http://www.w3.org/2000/svg" width="320" height="112" viewBox="0 0 80 28"><path fill="white" fill-rule="evenodd" d="%s"/></svg>'
			image.load_svg_from_string(svg%SILHOUETTES[key])
			image.generate_mipmaps()
			_weapons[key]=ImageTexture.create_from_image(image)
		var icon:=Art.view(_weapons[key],Vector2(70,25))
		icon.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.modulate=K.FG
		icon.size_flags_vertical=SHRINK
		icon.mouse_filter=Control.MOUSE_FILTER_PASS
		icon.tooltip_text=WEAPONS[key]
		body.add_child(icon)
	else:
		K.txt(body,ACTIONS[kind],15,K.MID,true)
	if hs: K.txt(body,"HS",15,K.GOLD,true)

static func _event(ui,grid: Control,board: Array,event: Dictionary,number: int,round_entry: Dictionary) -> void:
	var actor: Dictionary=board[int(event.actor)]
	var target:=int(event.get("target",-1))
	var has_target:=target>=0 and target<board.size()
	var tint:=Broadcast.recorded_team_tint(round_entry,int(actor.get("team",0)))
	var line:=K.row(K.margin(K.panel(grid,K.ROW),12,0),7)
	line.custom_minimum_size.y=47
	K.txt(line,"%02d"%number,14,K.MUTED,true,false,24)
	_player(ui,line,actor,"ProLiveKillActor_%d_"%number,16,30,tint)
	_event_action(line,event)
	if has_target:
		K.icon(line,"next",14,K.MUTED)
		var other: Dictionary=board[target]
		_player(ui,line,other,"ProLiveKillTarget_%d_"%number,16,30,Broadcast.recorded_team_tint(round_entry,int(other.get("team",1))))
	else:
		K.txt(line,"",15,K.MID,false,true)

static func _killfeed(ui,parent: Control,result: Dictionary,session: Dictionary,width: float) -> void:
	var box:=K.column(parent,6)
	box.name="ProLiveKillfeed"
	var heading:=K.row(K.margin(box,3,6),12)
	K.icon(heading,"stats",22,K.FG)
	var rounds: Array=result.rounds
	if rounds.is_empty():
		K.txt(heading,"События появятся после первого раунда",19,K.MID,true)
		return
	var last: Dictionary=rounds.back()
	var winner:=0 if last.winner=="YOU" else 1
	var team:=_team_data(result,session,winner)
	K.txt(heading,"Раунд %02d"%rounds.size(),22,K.FG,true)
	var tint:=Broadcast.recorded_team_tint(last,winner)
	K.icon(heading,"check",20,tint)
	K.txt(heading,str(team.name),20,tint,true,true)
	var details:=_round_reason(str(last.get("reason","")))
	if not str(last.get("site","")).is_empty(): details+="   ·   Сайт "+str(last.site)
	var alive: Array=last.get("alive_counts",[])
	if alive.size()>=2: details+="   /   В живых  %d : %d"%[alive[0],alive[1]]
	K.txt(heading,details,17,K.MID,true)
	var grid:=GridContainer.new()
	grid.columns=3 if width>=1740 else 2 if width>=1120 else 1
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",4)
	box.add_child(grid)
	var board: Array=result.scoreboard
	for raw in last.get("events",[]):
		if not raw is Dictionary or not ACTIONS.has(raw.get("type","")): continue
		var actor:=int(raw.get("actor",-1))
		if actor>=0 and actor<board.size(): _event(ui,grid,board,raw,grid.get_child_count()+1,last)

static func _mvp(ui,parent: Control,result: Dictionary,session: Dictionary,team_zero_ct: bool) -> void:
	var board: Array=result.scoreboard
	if board.is_empty(): return
	var p: Dictionary=board[clampi(int(result.get("mvp_index",0)),0,board.size()-1)]
	var side:=int(p.get("team",0))
	var team:=_team_data(result,session,side)
	var won: bool=bool(result.won)==(int(session.get("human_side",0))==0)
	var vals:=_numbers(p,result.rounds.size(),0)
	var wrap:=K.column(K.margin(K.panel(parent,Color("#241f1c")),18,6),4)
	wrap.name="ProLiveMVP"
	var line:=K.row(wrap,16)
	K.icon(line,"star",26,K.GOLD)
	K.txt(line,"ИГРОК КАРТЫ" if int(session.get("best_of",1))>1 else "ИГРОК МАТЧА",16,K.GOLD,true)
	_player(ui,line,p,"ProLiveMVPProfile",21,42,K.FG).name="ProLiveMVPProfile"
	_team_title(ui,line,team,Broadcast.team_tint(side,team_zero_ct),17)
	if parent.get_viewport_rect().size.x<1500: line=K.row(wrap,16)
	K.txt(line,"%s     /     %s K/D/A     /     %s ADR     /     %s KAST"%[_role_name(p),vals[0],vals[1],vals[2]],16,K.MID,true)
	K.txt(line,vals[6]+" RTG",20,K.GOLD,true)
	K.txt(line,"ВАШ ИТОГ",14,K.MUTED,true)
	K.txt(line,"ПОБЕДА" if won else "ПОРАЖЕНИЕ",16,K.LIME if won else RED,true)

static func _render(ui,parent: Control,session: Dictionary,stage: String) -> void:
	var simulator=session.get("simulator")
	if simulator==null:
		K.txt(parent,"Матч недоступен.",18,K.MID)
		return
	var result: Dictionary=simulator.result
	var ct:=_team_zero_is_ct(result,session,stage)
	var standalone:bool=parent.has_meta("match_broadcast") or parent.get_window()!=ui.get_window()
	var width:=parent.size.x
	if width<100:
		width=parent.get_viewport_rect().size.x*0.94-48 if standalone else preload("res://scripts/interface_ui.gd").workspace_size(ui).x
	var root:=K.column(parent,14)
	if not standalone and not session.get("scrim",false):
		var bar:=K.row(root,12)
		K.icon(bar,"brand",25,K.tint(0))
		K.txt(bar,"HLTV",23,K.FG,true)
		K.icon(bar,"next",16,K.MUTED)
		K.txt(bar,str(session.get("tier",""))+"   /   "+("Просмотр" if session.get("trial_match",false) else "Официальный матч"),18,K.MID,true,true)
		K.txt(bar,"ЗАВЕРШЁН" if stage=="FINAL" else "В ЭФИРЕ",16,K.LIME if stage=="FINAL" else RED,true)
	_hero(ui,root,session,result,stage,ct,width<1500)
	_timeline(root,result,width)
	var teams: BoxContainer=K.column(root,14) if width<1440 else K.row(root,14)
	var totals:=_event_totals(result)
	var compact:=width<1830 and width>=1440 or width<920
	for side in 2:
		_team_card(ui,teams,result,session,side,stage,totals,ct,compact)
	if stage=="FINAL": _mvp(ui,root,result,session,ct)
	_killfeed(ui,root,result,session,width)
