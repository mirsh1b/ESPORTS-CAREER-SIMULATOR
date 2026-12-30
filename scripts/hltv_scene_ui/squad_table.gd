extends RefCounted
## Uses the exact same account/person disclosure and click-time UID checks as Contacts.
const S=preload("res://scripts/hltv_scene_ui/squad_kit.gd")
const Five=preload("res://scripts/contracts_lineup.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Roles=preload("res://scripts/hltv_teams/role_labels.gd")
const Role=preload("res://scripts/role_choice.gd")
const Links=preload("res://scripts/link_faceit_connections.gd")
const Calendar=preload("res://scripts/career_calendar.gd")
const K=preload("res://scripts/hltv_teams/kit.gd")

const Reports=preload("res://scripts/hltv_scene_ui/squad_stats.gd")

static func snapshot(ui,entries:Array,tag:String,joined:bool)->Array:
	var c:Dictionary=ui.career
	var signed:=not tag.is_empty()
	var view:Array=[]
	var visibility:=Links.visibility_snapshot(c)
	for i in mini(5,entries.size()):
		var src:Dictionary=entries[i] if entries[i] is Dictionary else {"id":str(entries[i])}
		var id:=str(src.get("id",""))
		if id.is_empty():continue
		var item:=Five._member(c,id,visibility,not signed and not joined)
		item.standin=bool(src.get("medical_standin",false))
		var details:=Roles.describe(c,id,src,true) if signed else {}
		view.append({"item":item,"role":str(details.get("heading",Role.title(str(item.role),true))),"assignment":str(details.get("assignment","")),"role_hint":str(details.get("hint","")),"ink":details.get("ink",Role.ink(str(item.role))),"signed":signed,"index":i+1})
	if signed:
		var periods:=Reports.Stint.Periods.new(c)
		var lineup:=view.map(func(x):return {"id":x.item.id})
		var totals:=Reports.official(ui,tag,lineup,periods)
		var practice:=Reports.scrims(c,tag,lineup,periods)
		for data in view:
			data.hltv=totals[data.item.id]
			data.practice=practice[data.item.id]
	else:
		for data in view:data.stats=Five.recent(c,data.item)
	return view

static func _form(p:Control,games:Array,w:int)->void:
	var f:=HBoxContainer.new()
	f.alignment=BoxContainer.ALIGNMENT_END;f.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	f.custom_minimum_size.x=w;f.add_theme_constant_override("separation",3);p.add_child(f)
	for i in range(-5,0):
		var row:Dictionary=games[i] if games.size()>=-i else {}
		var empty:=row.is_empty()
		var won:=bool(row.get("won",false))
		var mark:="·" if empty else ("В" if won else "П")
		var bg:=Color("#223146") if empty else (Color("#183c36") if won else Color("#432c38"))
		var square:=S.panel(f,bg,Color.TRANSPARENT,0)
		square.custom_minimum_size=Vector2(maxi(23,S.font_px(p,14)+5),maxi(27,S.font_px(p,14)+6));square.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		square.mouse_filter=Control.MOUSE_FILTER_PASS
		square.tooltip_text="Нет данных" if empty else "%s · %s\n%s · %s"%[Calendar.date_text(int(row.day)),str(row.get("map","")),"Победа" if won else "Поражение",str(row.get("score",""))]
		if row.has_all(["kills","deaths"]):square.tooltip_text+=" · %d/%d"%[row.kills,row.deaths]
		var l:=S.text(square,mark,14,S.DIM if empty else (S.TEAL if won else K.RED),true)
		l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

static func _identity(ui,p:Control,data:Dictionary,compact:bool)->void:
	var item:Dictionary=data.item
	var who:=S.box(p,true,12)
	who.size_flags_stretch_ratio=1.3
	var face:=S.panel(who,S.RAISED,S.RULE)
	face.custom_minimum_size=Vector2(52,52)
	face.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN;face.size_flags_vertical=Control.SIZE_SHRINK_CENTER;face.clip_contents=true
	var photo:Texture2D=null
	if item.known:photo=Art.account_avatar(ui.career,item.id,str(item.get("slot","")) if item.id=="you" else "")
	if photo!=null:S.image(face,photo,52,52,true)
	else:
		var neutral:=S.image(face,K.symbol("team"),30,30);neutral.modulate=S.DIM;neutral.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	var names:=S.box(who)
	names.alignment=BoxContainer.ALIGNMENT_CENTER
	Five.profile(ui,names,item)
	var identity:=names.get_child(0) as Control
	identity.custom_minimum_size=Vector2(0,26);identity.add_theme_font_size_override("font_size",S.font_px(p,23))
	identity.add_theme_font_override("font",K.BOLD)
	if identity is Button:
		var button:=identity as Button
		button.name="HLTVRosterProfile_"+str(data.index)
		button.icon=null
		button.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		button.add_theme_stylebox_override("focus",K.skin(Color.TRANSPARENT,S.ICE,3,2))
	var sub:="Профиль FACEIT не указан" if not item.known else ("Матчей FACEIT: %d"%int(item.matches) if int(item.matches)>=0 else "Профиль FACEIT")
	if data.signed:
		sub=("Карт на праках: " if data.scrims else "Карт HLTV: ")+(str(data.stats.maps) if data.stats.maps>=0 else "—")
		var other:Dictionary=data.hltv if data.scrims else data.practice
		if not compact and other.has("rating"):
			sub+=("   ·   Рейтинг HLTV  " if data.scrims else "   ·   Рейтинг на праках  ")+"%.2f"%other.rating
	if compact:sub=str(data.role)+(" · "+str(data.assignment) if not str(data.assignment).is_empty() else "")+(" · "+sub if data.signed else "")
	S.text(names,sub,15,S.SUB,true if compact else false)

static func _role(p:Control,data:Dictionary,w:int)->void:
	var r:=VBoxContainer.new();p.add_child(r)
	r.alignment=BoxContainer.ALIGNMENT_CENTER;r.custom_minimum_size.x=w
	r.size_flags_horizontal=Control.SIZE_EXPAND_FILL;r.size_flags_stretch_ratio=.76
	var l:=S.text(r,str(data.role),17,data.ink,true)
	l.tooltip_text=str(data.role_hint);l.mouse_filter=Control.MOUSE_FILTER_PASS
	if not str(data.assignment).is_empty():
		var a:=S.text(r,str(data.assignment),15,S.SUB);a.tooltip_text=str(data.role_hint);a.mouse_filter=Control.MOUSE_FILTER_PASS

static func _metrics(p:Control,data:Dictionary,compact:bool)->void:
	var v:Dictionary=data.stats
	var e:=int(data.item.elo)
	var hint:="FACEIT · %d матчей с данными в последних 20, без предыстории"%int(v.count)
	if data.signed:hint="Праки · сохранённые отчёты за текущий период в клубе" if data.scrims else "HLTV · официальные карты за текущий период в клубе"
	var values:=[
		["Рейтинг","%.2f"%float(v.rating) if v.has("rating") else "—",104,S.ICE] if data.signed else ["ELO",str(e) if e>=0 else "—",104,S.ICE],
		["ADR","%.1f"%float(v.adr) if float(v.adr)>=0 else "—",74,S.INK],
		["K/D","%.2f"%float(v.kd) if v.kd_available else "—",71,S.INK],
		["Победы","%d%%"%roundi(float(v.winrate)) if int(v.count)>0 else "—",88,S.INK]]
	if compact:
		var flow:=HFlowContainer.new()
		flow.add_theme_constant_override("h_separation",13);flow.add_theme_constant_override("v_separation",6)
		p.add_child(flow)
		for field in values:
			var caption:=str(field[0])+"  "+str(field[1])
			var l:=S.text(flow,caption,17,field[3],true)
			l.name="SquadCompactMetric"+str(flow.get_child_count())
			l.clip_text=false;l.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
			# Let HFlow wrap complete, readable tokens even below the minimum resolution.
			l.custom_minimum_size.x=ceilf(l.get_theme_font("font").get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,l.get_theme_font_size("font_size")).x)+3
		_form(flow,v.last_five,132)
		return
	for i in values.size():
		var field:Array=values[i]
		var value:=S.cell(p,str(field[1]),int(field[2]),21 if i==0 else 18,field[3],i==0,true)
		value.mouse_filter=Control.MOUSE_FILTER_PASS
		value.tooltip_text=("ELO основного аккаунта" if data.item.id=="you" else "FACEIT ELO") if i==0 and not data.signed else str(field[0])+" · "+hint
	_form(p,v.last_five,132)

static func build(ui,p:Control,view:Array,compact:bool,invite:Callable,empty_reason:String,switch_stats:Callable,scrims:bool)->void:
	var signed:=switch_stats.is_valid()
	var shell:=S.panel(p,S.SURFACE,S.RULE)
	shell.name="HLTVStartingFive"
	var body:=S.box(shell)
	var heading:=S.box(S.margins(body,20,15,20,13),true,12)
	S.image(heading,K.symbol("team"),24,24).modulate=S.ICE
	var h:=S.text(heading,"Игроки состава",24,S.INK,true);h.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if signed:
		var tabs:=S.box(heading,true,5)
		tabs.size_flags_horizontal=Control.SIZE_SHRINK_END
		for practice in [false,true]:
			var tab:=S.action(ui,tabs,"SquadScrims" if practice else "SquadHLTV","Праки" if practice else "HLTV",switch_stats.bind(practice),practice==scrims,"a_chart" if practice else "a_logo")
			tab.custom_minimum_size=Vector2(maxf(115,S.font_px(p,17)*5+38),36)
			tab.alignment=HORIZONTAL_ALIGNMENT_CENTER
			tab.tooltip_text="Тренировочные карты клуба" if practice else "Официальные карты клуба"
	S.tag(heading,"%d / 5"%view.size(),S.TEAL)
	if not compact:
		var head:=S.box(S.margins(S.panel(body,S.RAISED,Color.TRANSPARENT),17,8,18,8),true,9)
		S.cell(head,"№",30,15,S.DIM,true)
		var n:=S.cell(head,"ИГРОК",0,15,S.DIM,true);n.size_flags_stretch_ratio=1.3
		var role_head:=S.cell(head,"РОЛЬ",170,15,S.DIM,true)
		role_head.size_flags_horizontal=Control.SIZE_EXPAND_FILL;role_head.size_flags_stretch_ratio=.76
		S.cell(head,"РЕЙТИНГ" if signed else "ELO",104,15,S.DIM,true,true)
		S.cell(head,"ADR",74,15,S.DIM,true,true);S.cell(head,"K/D",71,15,S.DIM,true,true)
		S.cell(head,"ПОБЕДЫ",88,15,S.DIM,true,true);S.cell(head,"ФОРМА · 5",132,15,S.DIM,true,true)
	for data:Dictionary in view:
		if signed:
			data.scrims=scrims
			data.stats=data.practice if scrims else data.hltv
		var own:bool=data.item.id=="you"
		var row_panel:=S.panel(body,Color("#183043") if own else S.SURFACE,Color.TRANSPARENT)
		var skin:=S.style(Color("#183043") if own else S.SURFACE,Color.TRANSPARENT,0,0)
		skin.border_width_left=3;skin.border_color=S.TEAL if own else S.SURFACE
		row_panel.add_theme_stylebox_override("panel",skin)
		var stack:=S.box(S.margins(row_panel,14,9,18,9),false,7)
		var row:=S.box(stack,true,9)
		S.cell(row,"%02d"%int(data.index),maxi(30,ceili(S.font_px(row,16)*1.65)) if compact else 30,16,S.TEAL if own else S.DIM,true)
		_identity(ui,row,data,compact)
		if not compact:_role(row,data,170)
		_metrics(stack if compact else row,data,compact)
		S.rule(body)
	if view.size()<5:
		var vac:=S.box(S.margins(body,20,16,20,16),true,14)
		var notes:=S.box(vac,false,4)
		S.text(notes,"Свободных мест: %d"%(5-view.size()),20,S.SUB,true)
		if not empty_reason.is_empty():S.text(notes,empty_reason,16,S.DIM,false,true)
		if invite.is_valid():
			var b:=S.action(ui,vac,"HLTVRosterInvite","Пригласить",invite,false,"team")
			b.size_flags_horizontal=Control.SIZE_SHRINK_END;b.custom_minimum_size.x=142;b.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var legend:="FACEIT: последние 20 матчей без предыстории. Форма: последние 5, новый справа. Тире означает, что данных нет."
	if signed:
		legend=("Праки · Сохранённые тренировочные карты" if scrims else "HLTV · Официальные карты")+" за текущий период в клубе. Форма за 5 последних карт, новая справа. Тире означает, что данных нет."
	var foot:=S.text(S.margins(body,20,10,20,11),legend,15,S.DIM,false,true)
	foot.name="HLTVRosterStatsLegend"
