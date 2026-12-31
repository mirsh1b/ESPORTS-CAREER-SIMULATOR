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

# Use a single shared canvas material for all player cards. Sampling the public
# portrait texture directly keeps avatar choices and portrait transparency intact.
static var _portrait_material:ShaderMaterial

static func _portrait(parent:Control,photo:Texture2D)->void:
	if photo==null:
		var fallback:=S.image(parent,K.symbol("team"),88,88)
		fallback.modulate=S.DIM
		fallback.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		return
	if _portrait_material==null:
		var shader:=Shader.new()
		shader.code="""
shader_type canvas_item;
void fragment() {
	vec2 dims = 1.0 / max(fwidth(UV), vec2(0.00001));
	vec2 uv = UV - vec2(0.5, 0.14);
	vec2 face = uv * dims / (dims.y * 1.18) + vec2(0.5, 0.14);
	vec4 photo = texture(TEXTURE, clamp(face, 0.0, 1.0));
	vec2 delta = (UV - vec2(0.6, 1.0)) * vec2(1.0, 0.86);
	vec3 backdrop = mix(vec3(0.267,0.384,0.541), vec3(0.102,0.161,0.235), smoothstep(0.0,0.75,length(delta)));
	float mask = 1.0 - smoothstep(0.28, 0.5, abs(face.x - 0.5));
	vec3 blend = mix(backdrop, photo.rgb, mask * photo.a);
	blend = mix(blend, vec3(0.075,0.122,0.188), smoothstep(0.45,0.99,UV.y));
	float radius = dims.y * 0.073;
	vec2 edge = vec2(min(UV.x,1.0-UV.x), UV.y) * dims;
	float corner = length(max(vec2(radius) - edge,vec2(0.0)));
	COLOR = vec4(blend, 1.0 - smoothstep(radius - 1.0, radius, corner));
}"""
		_portrait_material=ShaderMaterial.new()
		_portrait_material.shader=shader
	var avatar:=S.image(parent,photo,1,1)
	avatar.size_flags_vertical=Control.SIZE_FILL
	avatar.stretch_mode=TextureRect.STRETCH_SCALE
	avatar.material=_portrait_material

static func _form(p:Control,games:Array,small:bool=false)->void:
	var f:=S.box(p,true,5)
	f.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	f.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	for i in range(-5,0):
		var row:Dictionary=games[i] if games.size()>=-i else {}
		var empty:=row.is_empty()
		var won:=bool(row.get("won",false))
		var mark:="·" if empty else ("В" if won else "П")
		var bg:=Color("#223047") if empty else (Color("#174b40") if won else Color("#512c38"))
		var square:=S.surface(f,0,bg,Color.TRANSPARENT,4)
		square.custom_minimum_size=Vector2(23 if small else 29,30 if small else 35)
		square.mouse_filter=Control.MOUSE_FILTER_PASS
		square.tooltip_text="Нет данных" if empty else "%s · %s\n%s · %s"%[Calendar.date_text(int(row.day)),str(row.get("map","")),"Победа" if won else "Поражение",str(row.get("score",""))]
		if row.has_all(["kills","deaths"]):square.tooltip_text+=" · %d/%d"%[row.kills,row.deaths]
		var l:=S.text(square,mark,17,S.DIM if empty else (Color("#76e7b6") if won else Color("#ff9da5")),true)
		l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

static func _values(data:Dictionary)->Array:
	var v:Dictionary=data.stats
	var e:=int(data.item.elo)
	return [
		["Рейтинг","%.2f"%float(v.rating) if v.has("rating") else "—"] if data.signed else ["ELO",str(e) if e>=0 else "—"],
		["ADR",("%.1f"%float(v.adr)).trim_suffix(".0") if float(v.adr)>=0 else "—"],
		["K/D","%.2f"%float(v.kd) if v.kd_available else "—"],
		["Победы","%d%%"%roundi(float(v.winrate)) if int(v.count)>0 else "—"]]

static func _context(data:Dictionary)->String:
	if not data.signed:
		if not data.item.known:return "Профиль FACEIT не указан"
		return "Матчей FACEIT: %d"%int(data.item.matches) if int(data.item.matches)>=0 else "Профиль FACEIT"
	var n:=int(data.stats.maps)
	if n<0:return "Нет данных"
	var unit:="карт"
	if n%100<11 or n%100>14:
		if n%10==1:unit="карта"
		elif n%10 in [2,3,4]:unit="карты"
	return "%d %s"%[n,unit]

static func _hint(data:Dictionary)->String:
	if not data.signed:return "FACEIT · %d матчей с данными в последних 20, без предыстории"%int(data.stats.count)
	var hint:=("Праки" if data.scrims else "HLTV")+" · "+_context(data)+" за текущий период в клубе"
	var other:Dictionary=data.hltv if data.scrims else data.practice
	if other.has("rating"):hint+=("\nРейтинг HLTV  " if data.scrims else "\nРейтинг на праках  ")+"%.2f"%other.rating
	return hint

static func _tip(ctrl:Control,hint:String)->void:
	ctrl.mouse_filter=Control.MOUSE_FILTER_PASS
	ctrl.tooltip_text=hint

static func _card(ui,p:Control,data:Dictionary,small:bool)->void:
	var item:Dictionary=data.item
	var own:bool=item.id=="you"
	var shell:=S.surface(p,1,S.PAPER,Color("#72bbff") if own else S.EDGE)
	var stack:=S.box(shell)
	var photo:=S.panel(stack,Color.TRANSPARENT,Color.TRANSPARENT)
	photo.custom_minimum_size.y=225
	_portrait(photo,Art.account_avatar(ui.career,item.id,str(item.get("slot","")) if own else "") if item.known else null)
	if own or item.standin:
		var corner:=S.margins(photo,16,16,0,0)
		var badge:=S.surface(corner,0,S.BLUE if own else S.GOLD,Color.TRANSPARENT,5)
		badge.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		badge.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
		var tag:=S.text(badge,"ТЫ" if own else "ЗАМЕНА",17,S.BG,true)
		tag.custom_minimum_size=Vector2(51 if own else 104,32)
		tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	if item.known:
		Five.profile(ui,photo,item)
		var link:=photo.get_child(-1) as Button
		link.name="HLTVRosterHeroProfile_"+str(data.index)
		link.accessibility_name=link.tooltip_text
		link.icon=null
		link.text=""
		link.custom_minimum_size=Vector2.ZERO
		S.link_style(link,18)
	var inset:=18 if small else 25
	var body:=S.box(S.margins(stack,inset,0,inset,24))
	var line:=S.box(body,true,8)
	line.custom_minimum_size.y=48
	Five.profile(ui,line,item)
	var nick:=line.get_child(0) as Control
	nick.custom_minimum_size=Vector2.ZERO
	nick.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if nick is Button:
		var button:=nick as Button
		button.name="HLTVRosterProfile_"+str(data.index)
		button.icon=null
		button.text=item.nick
		S.link_style(button,32 if small else 35,S.INK,S.TITLE)
		S.image(line,K.symbol("open"),21,21).modulate=S.BLUE
	else:
		nick.add_theme_font_override("font",S.TITLE)
		nick.add_theme_font_size_override("font_size",27)
	var role:=S.text(body,str(data.role),23,S.BLUE)
	role.custom_minimum_size.y=29
	_tip(role,str(data.role_hint))
	if not str(data.assignment).is_empty():S.text(body,str(data.assignment),17,S.MUTED)
	S.rule(S.margins(body,0,20,0,24))
	var stats:=S.box(body,true)
	stats.custom_minimum_size.y=76
	var fields:=_values(data)
	for j in 3:
		if j>0:S.spacer(stats)
		var field:=S.box(stats,false,2)
		field.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		field.custom_minimum_size.x=[98,68,61][j] if not small else [88,63,59][j]
		field.alignment=BoxContainer.ALIGNMENT_CENTER
		S.text(field,fields[j][0],19 if small else 21,S.MUTED)
		S.title(field,fields[j][1],35 if j==0 else (24 if small else 27))
		_tip(field,_hint(data))
	var bottom:=S.box(S.margins(body,0,21,0,0),true,7)
	_form(bottom,data.stats.last_five,small)
	var victory:=S.text(bottom,fields[3][1]+" побед" if data.stats.count>0 else "Нет карт",19 if small else 21,S.MUTED)
	victory.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	victory.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_tip(victory,_hint(data)+"\nПоследняя карта справа.")

static func _row(ui,p:Control,data:Dictionary,compact:bool,signed:bool)->void:
	var head:=data.is_empty()
	var own:bool=not head and data.item.id=="you"
	var base:=S.surface(p,0,Color("#19374b") if own else S.PAPER,Color.TRANSPARENT,0)
	if own:
		var skin:=base.get_theme_stylebox("panel") as StyleBoxFlat
		skin.border_width_left=3
		skin.border_color=S.TEAL
	var body:=S.box(S.margins(base,22,10,12,10),false,8)
	var row:=S.box(body,true,8)
	row.custom_minimum_size.y=44 if head else 75
	if head:
		var who:=S.cell(row,"Игрок",0,21,S.MUTED,true)
		who.size_flags_stretch_ratio=1.3
		var role:=S.cell(row,"Роль",0,21,S.MUTED)
		role.size_flags_stretch_ratio=1.0
		for field in [["Рейтинг" if signed else "ELO",.70],["ADR",.46],["K/D",.46],["Победы",.55]]:
			var label:=S.cell(row,field[0],0,21,S.MUTED)
			label.size_flags_stretch_ratio=field[1]
		S.cell(row,"Форма",199,21,S.MUTED)
	else:
		var who:=S.box(row,true,17)
		who.size_flags_stretch_ratio=1.3
		var item:Dictionary=data.item
		if item.known:
			S.image(who,Art.account_avatar(ui.career,item.id,str(item.get("slot","")) if own else ""),71,71,true)
		else:S.image(who,K.symbol("team"),71,71).modulate=S.DIM
		var names:=S.box(who,false,1)
		names.alignment=BoxContainer.ALIGNMENT_CENTER
		Five.profile(ui,names,item)
		var nameplate:=names.get_child(-1) as Control
		nameplate.custom_minimum_size=Vector2(0,30)
		if nameplate is Button:
			var button:=nameplate as Button
			button.name="HLTVRosterProfile_"+str(data.index)
			button.icon=null
			button.text=item.nick
			S.link_style(button,26,S.INK,K.BOLD)
		var sub:=("Ты   ·   " if own else ("Замена   ·   " if item.standin else ""))+_context(data)
		if compact:sub=str(data.role)+"   ·   "+sub
		_tip(S.text(names,sub,17,S.MUTED),_hint(data))
		var values:=_values(data)
		if compact:
			var flow:=HFlowContainer.new()
			flow.add_theme_constant_override("h_separation",15)
			body.add_child(flow)
			for field in values:
				var val:=S.text(flow,str(field[0])+"  "+str(field[1]),18,S.INK,true)
				val.name="SquadCompactMetric"+str(flow.get_child_count())
				val.clip_text=false
				val.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
				val.custom_minimum_size.x=ceilf(K.BOLD.get_string_size(val.text,HORIZONTAL_ALIGNMENT_LEFT,-1,val.get_theme_font_size("font_size")).x)+3
			_form(flow,data.stats.last_five,true)
		else:
			var roles:=S.box(row)
			roles.alignment=BoxContainer.ALIGNMENT_CENTER
			_tip(S.text(roles,str(data.role),26,S.INK),str(data.role_hint))
			if not str(data.assignment).is_empty():S.text(roles,str(data.assignment),17,S.MUTED)
			for i in values.size():
				var field:=S.box(row,false,7)
				field.alignment=BoxContainer.ALIGNMENT_CENTER
				field.size_flags_stretch_ratio=[.70,.46,.46,.55][i]
				_tip(field,_hint(data))
				S.text(field,values[i][1],26,S.INK,i==0)
				if i==0 and signed and data.stats.has("rating"):
					var track:=S.surface(field,0,Color("#243344"),Color.TRANSPARENT,5)
					track.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
					track.custom_minimum_size=Vector2(95,10)
					var bar:=S.surface(track,0,S.BLUE,Color.TRANSPARENT,5)
					bar.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
					bar.custom_minimum_size.x=95*clampf(float(data.stats.rating)/1.5,0,1)
			var form:=S.box(row,true)
			form.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
			form.custom_minimum_size.x=199
			_form(form,data.stats.last_five)
	S.rule(p)

static func build(ui,p:Control,view:Array,compact:bool,invite:Callable,empty_reason:String,switch_stats:Callable,scrims:bool,layout:Callable,cards:bool,columns:int,small:bool)->void:
	var signed:=switch_stats.is_valid()
	var shell:=S.surface(p,0 if cards else 27,Color.TRANSPARENT if cards else S.PAPER,Color.TRANSPARENT if cards else S.EDGE)
	shell.name="HLTVStartingFive"
	shell.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var body:=S.box(shell)
	var heading:=S.box(body,true,16)
	var h:=S.title(heading,"Стартовая пятёрка" if signed else "Игроки состава",28 if cards or compact else 35)
	h.custom_minimum_size.x=ceilf(S.TITLE.get_string_size(h.text,HORIZONTAL_ALIGNMENT_LEFT,-1,h.get_theme_font_size("font_size")).x)+4
	var count:=S.title(heading,"%d / 5"%view.size(),28 if cards or compact else 35,S.BLUE)
	count.name="HLTVSquadCount"
	count.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if signed:
		if not compact:
			var mode:=S.tabs(heading)
			S.tab(ui,mode,"SquadCards","Карточки",layout.bind(true),cards,"grid")
			S.tab(ui,mode,"SquadTable","Таблица",layout.bind(false),not cards,"list")
		var stats:=S.tabs(heading)
		S.tab(ui,stats,"SquadHLTV","HLTV",switch_stats.bind(false),not scrims)
		S.tab(ui,stats,"SquadScrims","Праки",switch_stats.bind(true),scrims)
	var grid:GridContainer
	if cards:
		grid=GridContainer.new()
		grid.columns=columns
		grid.add_theme_constant_override("h_separation",20)
		grid.add_theme_constant_override("v_separation",20)
		S.margins(body,0,17,0,0).add_child(grid)
	elif not compact:_row(ui,body,{},false,signed)
	for data:Dictionary in view:
		if signed:
			data.scrims=scrims
			data.stats=data.practice if scrims else data.hltv
		if cards:_card(ui,grid,data,small)
		else:_row(ui,body,data,compact,signed)
	if view.size()<5:
		var vac:=S.box(S.margins(body,20,16,20,16),true,14)
		var notes:=S.box(vac,false,4)
		S.text(notes,"Свободных мест: %d"%(5-view.size()),20,S.SUB,true)
		if not empty_reason.is_empty():S.text(notes,empty_reason,16,S.DIM,false,true)
		if invite.is_valid():
			var b:=S.action(ui,vac,"HLTVRosterInvite","Пригласить",invite,false,"team")
			b.size_flags_horizontal=Control.SIZE_SHRINK_END;b.custom_minimum_size.x=142;b.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	if not cards:
		var legend:="FACEIT · Последние 20 матчей без предыстории. Форма за пять матчей, последний справа."
		if signed:legend=("Тренировочные" if scrims else "Официальные")+" карты за текущий период в клубе. Последняя карта справа."
		var foot:=S.text(S.margins(body,11,20,11,0),legend,21,S.MUTED,false,true)
		foot.name="HLTVRosterStatsLegend"
