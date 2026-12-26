extends VBoxContainer
## Only display already selected editions. Exact source dictionaries, not title lookups,
## are passed into the existing result/bracket navigation.
const U=preload("res://scripts/tournament_ui/compact/skin.gd")
const Desk=preload("res://scripts/hltv_tournament_desk.gd")
const Sheet=preload("res://scripts/hltv_fixture_view.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Names=preload("res://scripts/game_data.gd")
const OpenStats=preload("res://scripts/open_circuit_score_ui.gd")
var ui:Control
var records:Array
var open:Callable
var date_of:Callable
var compact:=false
var requested_focus:=""
var built:=false
var pending:=false

func setup(owner_ui:Control,events:Array,on_open:Callable,on_date:Callable)->void:
	ui=owner_ui;records=events;open=on_open;date_of=on_date
	name="TournamentArchiveRows"
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation",3)
	resized.connect(_queue)
	get_viewport().size_changed.connect(_queue)
	_queue()
func _queue()->void:
	if not pending:pending=true;_layout.call_deferred()
func _layout()->void:
	pending=false
	if not is_inside_tree() or size.x<16:return
	var narrow:=size.x<930 or get_viewport_rect().size.aspect()<1.45
	if built and narrow==compact:return
	var previous:=get_viewport().gui_get_focus_owner()
	var focus:=str(previous.name) if previous!=null and is_ancestor_of(previous) else requested_focus
	requested_focus=""
	built=true;compact=narrow
	for c in get_children():remove_child(c);c.queue_free()
	if not compact and not records.is_empty():
		var labels:=Sheet.row(U.panel(self,U.DEEP,12,5,0),15)
		_fixed(U.label(labels,"УРОВЕНЬ  /  ДАТА",15,U.MUTED,true,1),174)
		U.label(labels,"ТУРНИР И ВЫПУСК",15,U.MUTED,true,1.35)
		U.label(labels,"ЧЕМПИОН",15,U.MUTED,true,1.0)
		_fixed(U.label(labels,"ПРИЗОВЫЕ",15,U.MUTED,true,1),193)
		_fixed(U.label(labels,"",15,U.MUTED),151)
	for i in records.size():_row(records[i],i)
	if not focus.is_empty():
		var target:=find_child(focus,true,false) as Button
		if is_instance_valid(target):target.grab_focus.call_deferred()

func _fixed(node:Control,w:int)->Control:
	node.custom_minimum_size.x=w;node.size_flags_horizontal=Control.SIZE_FILL
	return node

func _row(e:Dictionary,i:int)->void:
	var amateur:=not e.has("tier")
	var tier:="OPEN" if amateur else str(e.get("tier",""))
	var tint:=U.tier(tier)
	var day:int=date_of.call(e)
	var row:=U.panel(self,U.SURFACE if i%2==0 else U.DEEP,12,7,5)
	var frame:=row.get_parent() as PanelContainer
	frame.set_meta("edition",{"name":str(e.get("name","")),"start":int(e.get("start",0)),"edition":int(e.get("edition",0)),"tier":tier})
	var line:=Sheet.row(row,15)
	var when:=Sheet.row(line,8)
	_fixed(when,222 if compact else 174)
	U.badge(when,"МИКС" if amateur else (tier if not tier.is_empty() else "—"),tint)
	U.label(when,Desk.date(day),17,U.BODY,true)
	var title:=Sheet.column(line,1)
	title.size_flags_stretch_ratio=1.35
	var caption:=str(e.get("name","")).strip_edges()
	if caption.is_empty():caption="Открытый кубок" if amateur else "Турнир"
	U.label(title,caption,21,U.INK,true,1)
	var edition:=int(e.get("edition",0))
	var start:=int(e.get("start",0))
	var series:="Выпуск №%d"%edition if edition>0 else "Любительский выпуск" if amateur else "Выпуск без номера"
	if start>0:series+="  ·  Старт "+Desk.date(start)
	U.label(title,series,15,U.MUTED,false,1)
	var rest:=Sheet.flow(row,10) as Container if compact else line as Container
	var champion:=Sheet.column(rest,0)
	if compact:champion.custom_minimum_size.x=260
	var result:Variant=e.get("champion")
	var blocked:=bool(e.get("recovery_blocked",false)) or str(e.get("status",""))=="CANCELLED"
	var winner:=""
	if not blocked:
		if amateur:
			if _index(result) and not OpenStats.slot(e,int(result)).is_empty():winner=OpenStats.team_name(e,int(result))
		elif result is String:winner=result.strip_edges()
	if winner.is_empty():
		U.label(champion,"Итог не подтверждён" if blocked else "Не сохранён",16,U.MUTED,false,1)
	elif amateur:
		U.label(champion,("Чемпион  ·  " if compact else "")+winner,18,U.INK,true,1)
	else:
		var club_row:=Sheet.row(champion,7)
		var link:=U.action(ui,club_row,Names.club_display_name(winner)+"  ↗",Callable(ui,"_open_club_page").bind(winner),U.BLUE)
		link.icon=U.Kit.crest(winner,Art.logo(winner))
		link.add_theme_constant_override("icon_max_width",25)
		link.add_theme_constant_override("h_separation",6)
		link.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		link.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		link.alignment=HORIZONTAL_ALIGNMENT_LEFT
		link.clip_text=true
		link.custom_minimum_size.y=24
		link.tooltip_text="Открыть клуб: "+Names.club_display_name(winner)
		link.disabled=Sheet.locked(ui) or str(winner).is_empty()
	var mvp:Variant=e.get("mvp",{})
	if not amateur and mvp is Dictionary and not str(mvp.get("id","")).is_empty():
		var text:="MVP · "+str(mvp.get("name",mvp.id))
		if Sheet.recorded(mvp.get("rating")):text+=" · %.2f RTG"%float(mvp.rating)
		var b:Button=ui._profile_button(str(mvp.id),text,19,0)
		Sheet.dress(b,tint,-1)
		b.tooltip_text=text;champion.add_child(b)
	var prize:=Sheet.column(rest,0)
	if not compact:_fixed(prize,193)
	else:prize.custom_minimum_size.x=167
	var amount:=int(e.get("prize",0)) if Sheet.recorded(e.get("prize")) else -1
	U.label(prize,"$"+U.Kit.grouped(amount) if amount>=0 else "—",20,U.GOLD,true,1)
	var pay:="На игрока" if amateur else "Призовой фонд"
	if not amateur and not winner.is_empty() and amount>0 and e.get("format","")!="PLAYOFF_8":
		pay="Победителю $"+U.Kit.grouped(roundi(amount*.6))
	U.label(prize,pay,15,U.MUTED,false,1)
	var key:="OpenCircuitArchive_%d_%d"%[start,i] if amateur else "TournamentArchiveTitle_"+tier+"_"+str(edition)
	if find_child(key,true,false)!=null:key+="_"+str(start)+"_"+str(i)
	var link:=U.action(ui,rest,"Сетка  ↗" if amateur else "Сетка и итоги  ↗",open.bind(e,key),tint,true)
	if not compact:_fixed(link,151)
	link.name=key
	link.tooltip_text="Открыть "+caption+" · "+series
	link.accessibility_name=link.tooltip_text
	link.disabled=Sheet.locked(ui)
	link.size_flags_vertical=Control.SIZE_SHRINK_CENTER

static func _index(v:Variant)->bool:
	if v is String:return str(v).is_valid_int() and int(v)>=0
	return (v is int or v is float) and is_finite(float(v)) and float(v)>=0 and floorf(float(v))==float(v)
