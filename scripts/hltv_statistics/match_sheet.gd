extends Control

## Official map report, including incomplete legacy rows. Inputs are inspected,
## never amended; player and event routing stays in the archive controller.
const K=preload("res://scripts/hltv_teams/kit.gd")
const MapMeta=preload("res://scripts/hltv_statistics/map_meta.gd")
const Stats=preload("res://scripts/pro_stats.gd")
const Names=preload("res://scripts/game_data.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Portal=preload("res://scripts/hltv_design.gd")
const Role=preload("res://scripts/role_choice.gd")
const Scene=preload("res://scripts/hltv_scene_ui.gd")
const Badge=preload("res://scripts/faceit_level_badge.gd")
# Relative widths leave space for parenthesized kills and assists at 720p.
const HEADERS:=[
	["K (HS)","Убийства (из них в голову)",1.32],
	["D","Смерти",0.68],
	["A (F)","Ассисты и флеш-ассисты",1.26],
	["ADR","Средний урон за раунд",1.0],
	["KAST","Раунды с убийством, помощью, выживанием или разменом",1.0],
	["RTG","Рейтинг за карту",1.0],
	["Дуэли","Первые дуэли: победы и поражения",1.0],
	["2+","Раунды с несколькими убийствами",0.78],
	["1vsX","Выигранные клатчи",0.96],
]
var host
var entry:Dictionary
var send:Callable
var pending:=false
var rendered_width:=-1

func setup(ui,m:Dictionary,callback:Callable)->void:
	host=ui
	entry=m
	send=callback
	rendered_width=-1
	custom_minimum_size=Vector2(1690,698)
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if not resized.is_connected(_queue_layout): resized.connect(_queue_layout)
	_queue_layout()

func _queue_layout()->void:
	if pending:return
	pending=true
	_render.call_deferred()

func _render()->void:
	pending=false
	if not is_inside_tree() or is_queued_for_deletion() or size.x<450:return
	# This fixed-height sheet lays out by width only. A vertical resize does
	# not need a second decode/layout of the same photo and 10 player rows.
	var pixels:=roundi(size.x)
	if rendered_width==pixels: return
	rendered_width=pixels
	K.wipe(self)
	var w:=size.x
	var mid:=w*0.5
	var scene:=K.block(self,0,0,w,199,K.CARD,K.LINE,15)
	scene.clip_children=CanvasItem.CLIP_CHILDREN_ONLY
	K.pic(scene,Art.map_art(str(entry.map)),0,0,w,199).stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	K.block(scene,0,0,w,199,Color("#081628ca"))
	var tournament:=K.hit(scene,"Турнир: "+str(entry.event),20,6,w-40,53,send.bind("group",{"key":"event","name":entry.event}))
	tournament.name="HLTVMatchEventLink"
	tournament.accessibility_name=tournament.tooltip_text
	MapMeta.badge(scene,entry,23,20)
	K.txt(tournament,str(entry.event),80,0,w-200,53,20,MapMeta.tint(entry),true,K.MID)
	var score:="%d  :  %d"%[entry.score_a,entry.score_b]
	K.txt(scene,score,mid-139,51,278,86,57,K.WHITE,true,K.MID)
	var last_round:=int(entry.rounds)
	K.txt(scene,"%s    /    Раунд %d    /    Карта завершена    ·    %s"%[str(entry.map).capitalize(),last_round,MapMeta.date_time(entry)],15,137,w-30,47,18,K.INK,true,K.MID)
	for side in 2:
		var tag:=str(entry.a if side==0 else entry.b)
		var title:=Names.club_display_name(tag)
		var ink:=K.SKY if side==0 else K.GOLD
		var b:=K.hit(scene,title,23 if side==0 else mid+151,36,mid-174,106,send.bind("group",{"key":"team","name":tag}))
		b.accessibility_name="Команда "+title
		K.pic(b,Art.logo(tag),mid-275 if side==0 else 8,8,90,90)
		K.txt(b,title,0 if side==0 else 123,0,mid-306,106,33,K.WHITE,true,K.END if side==0 else K.START)
		_side(side,tag,title,ink,mid-11)
	K.txt(self,"K (HS): убийства (в голову)    ·    A (F): ассисты (после ослепления)    ·    Дуэли: первые контакты    ·    2+: мультикиллы    ·    1vsX: клатчи    ·    —: данных нет",12,656,w-24,38,16,K.MUTED,false,K.MID)

func _side(side:int,tag:String,title:String,ink:Color,w:float)->void:
	var card:=K.block(self,0 if side==0 else w+22,220,w,434,K.CARD,K.LINE,14)
	card.name="HLTVBroadcastTeamHome" if side==0 else "HLTVBroadcastTeamAway"
	var club:=K.hit(card,"История команды "+title,13,9,w-28,56,send.bind("group",{"key":"team","name":tag}))
	club.name="HLTVBroadcastTeamLinkHome" if side==0 else "HLTVBroadcastTeamLinkAway"
	club.accessibility_name=club.tooltip_text
	K.pic(club,Art.logo(tag),10,8,40,40)
	K.txt(club,title,66,0,w-360,56,23,K.WHITE,true)
	var win:bool=(entry.score_a>entry.score_b)==(side==0)
	K.txt(club,"Победа" if win else "Поражение",w-256,0,215,56,18,K.GREEN if win else K.RED,true,K.END)
	var player_w:=maxf(282.0,w*0.34)
	var unit:=(w-12-player_w)/9.0
	var elo_x:=player_w-97
	var cells:Array[Vector2]=[]
	var x:=player_w
	K.block(card,1,73,w-2,46,K.DARK)
	K.txt(card,"Игрок",19,73,elo_x-25,46,16,ink,true)
	K.txt(card,"FACEIT ELO",elo_x,73,94,46,15,ink,true,K.MID)
	for col in HEADERS:
		var width:=unit*float(col[2])
		cells.append(Vector2(x,width))
		var label:=K.txt(card,col[0],x,73,width,46,15,ink,true,K.MID)
		x+=width
		label.tooltip_text=col[1]
		label.mouse_filter=Control.MOUSE_FILTER_PASS
	var rows:Array=[]
	for p in entry.rows:
		if int(p[Stats.SIDE])==side:rows.append(p)
	rows.sort_custom(func(a:Array,b:Array):return int(a[Stats.K])>int(b[Stats.K]) if a[Stats.K]!=b[Stats.K] else float(a[Stats.RATING])>float(b[Stats.RATING]))
	for i in rows.size():
		var p:Array=rows[i]
		var y:=119+61*i
		var id:=str(p[Stats.ID])
		var nickname:=str(p[Stats.NAME])
		var b:=K.hit(card,"Профиль HLTV: "+nickname,1,y,w-2,61,send.bind("player",{"id":id,"name":nickname}))
		b.name="HLTVPlayer_"+id
		b.accessibility_name=b.tooltip_text
		var pic:=K.block(b,14,10,41,41,K.HIGH,K.CLEAR,8)
		pic.clip_children=CanvasItem.CLIP_CHILDREN_ONLY
		K.pic(pic,Portal.portrait(host,id),0,0,41,41)
		K.txt(b,nickname,64,4,elo_x-70,28,18,K.WHITE,true)
		var role:=Role.recorded({"role":p[Stats.ROLE]})
		K.txt(b,Role.title(role,true) if role in Role.ROLES else "Роль не указана",64,31,elo_x-70,25,15,Role.ink(role))
		_faceit(b,id,elo_x)
		var values:=_values(p)
		for j in values.size():
			var color:=K.INK
			if j==4 and float(p[Stats.KAST])/maxf(1,entry.rounds)>=0.75:color=K.GREEN
			if j==5:color=K.GREEN if p[Stats.RATING]>=1.15 else (K.RED if p[Stats.RATING]<0.9 else K.INK)
			K.txt(b,str(values[j]),cells[j].x,0,cells[j].y,61,16,K.DIM if values[j]=="—" else color,j==5,K.MID)
		if i<4:K.block(b,19,60,w-40,1,K.LINE)

func _faceit(row:Button,id:String,x:float)->void:
	var archive:Variant=entry.get("faceit_elo")
	var points:=Stats.lineup_elo({"elo":archive.get(id)}) if archive is Dictionary else -1
	var stored:=points>=100
	if not stored:points=Scene.faceit_elo(host,id)
	if points<100:
		K.txt(row,"—",x,0,94,61,16,K.DIM,false,K.MID)
		return
	var when:="на карте" if stored else "сейчас"
	row.tooltip_text+="\nFACEIT "+when+": "+Badge.description(points,true)
	row.accessibility_name=row.tooltip_text
	K.pic(row,Badge.texture(points),x,14,32,32)
	K.txt(row,str(points),x+34,6,59,26,17,K.INK,true,K.MID)
	K.txt(row,when,x+31,31,65,21,13,K.MUTED if stored else K.SKY,false,K.MID)

func _values(p:Array)->Array:
	var rounds:=maxf(1.0,float(entry.rounds))
	var duels:="%d:%d"%[p[Stats.OPENING_WINS],p[Stats.OPENING_LOSSES]] if p.size()>Stats.OPENING_LOSSES else "—"
	var multi:=str(int(p[Stats.MULTI])) if p.size()>Stats.MULTI else "—"
	var kast:="%.0f%%"%(100.0*float(p[Stats.KAST])/rounds)
	var clutch:=str(int(p[Stats.CLUTCH_WINS])) if p.size()>Stats.CLUTCH_WINS else "—"
	var kills:="%d (%d)"%[p[Stats.K],p[Stats.HS]]
	var assists:="%d (%s)"%[p[Stats.A],str(int(p[Stats.FLASH_ASSISTS])) if p.size()>Stats.FLASH_ASSISTS else "—"]
	return [kills,str(int(p[Stats.D])),assists,"%.1f"%(float(p[Stats.DMG])/rounds),kast,"%.2f"%float(p[Stats.RATING]),duels,multi,clutch]
