extends RefCounted

const HUD=preload("res://scripts/faceit_profile_hud.gd")
const Finish=preload("res://scripts/faceit_profile_finish.gd")
const AgeUI = preload("res://scripts/player_age_ui.gd")
const Chemistry=preload("res://scripts/team_chemistry.gd")
const UI=preload("res://scripts/interface_ui.gd")
const World=preload("res://scripts/faceit_world.gd")
const Art=preload("res://scripts/visual_assets.gd")
const LevelBadge=preload("res://scripts/faceit_level_badge.gd")
const WHITE:=Color("#eaf1fa")
const MUTED:=Color("#a8b8cb")
const ACCENT:=Color("#ff9158")
const GREEN:=Color("#72e0ab")
const RED:=Color("#f18e97")
const LINE:=Color("#393939")
const PANEL:=Color("#1b1b1b")

static func loc(_ui,ru: String,_en: String) -> String:
	return ru

static func tint(value: float) -> Color:
	return GREEN if value>50.05 else (RED if value<49.95 else ACCENT)

static func label(parent: Control,content: String,size: int,color: Color=WHITE,wrap: bool=false) -> Label:
	var item:=Label.new()
	item.text=content
	item.add_theme_font_size_override("font_size",size)
	item.add_theme_color_override("font_color",color)
	if wrap: item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(item)
	return item

static func stack(parent: Control,gap: int=5) -> VBoxContainer:
	var body:=VBoxContainer.new()
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",gap)
	parent.add_child(body)
	return body

static func row(parent: Control,gap: int=8) -> HBoxContainer:
	var box:=HBoxContainer.new()
	box.add_theme_constant_override("separation",gap)
	parent.add_child(box)
	return box

static func panel(parent: Control,accent: Color=LINE,pad: int=9) -> VBoxContainer:
	var frame:=PanelContainer.new()
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var style:=UI.surface(PANEL,accent,12)
	style.content_margin_left=pad
	style.content_margin_right=pad
	style.content_margin_top=pad
	style.content_margin_bottom=pad
	frame.add_theme_stylebox_override("panel",style)
	parent.add_child(frame)
	return stack(frame,5)

static func button(parent: Control,text: String,id: String,callback: Callable,selected: bool=false) -> Button:
	var b:=Button.new()
	b.name=id
	b.text=text
	b.custom_minimum_size.y=UI.BUTTON_HEIGHT
	b.add_theme_font_size_override("font_size",12)
	b.add_theme_stylebox_override("normal",UI.surface(Color("#203b45") if selected else Color("#192735"),ACCENT if selected else LINE,5))
	b.add_theme_stylebox_override("hover",UI.surface(Color("#294755"),ACCENT,5))
	b.add_theme_color_override("font_color",ACCENT if selected else WHITE)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

# A visible identity is never resolved to a hidden smurf owner. Other human
# accounts are not exposed in an NPC's list.
static func entries(ui,p: Dictionary) -> Array:
	var c: Dictionary=ui.career
	var id:=Chemistry.identity(c,p)
	var me:=Chemistry.identity(c,{"id":"you"})
	var day:=int(c.get("day",1))
	var result: Array=[]
	if id!=me:
		var record:=Chemistry.row(c,id,me)
		result.append({"id":me,"name":str(c.get("player_name","You")),"record":record,"score":Chemistry.score(record,day),"mine":true,"elo":int(c.get("elo",650))})
	for partner in Chemistry.partners(c,id,day):
		var other:=str(partner["id"])
		if other==me or other=="you" or other.begins_with("you@"): continue
		var person:=World.profile(c,other)
		if person.is_empty(): continue
		result.append({"id":other,"name":str(person.get("name",other)),"record":partner["record"],"score":partner["score"],"mine":false,"elo":int(person.get("elo",650))})
	return result

static func _ignore_mouse(node: Control) -> void:
	node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		if child is Control: _ignore_mouse(child)

static func select(ui,profile: String,target: String) -> void:
	if ui.active_page!="PROFILE" or ui.profile_tab!="CHEMISTRY": return
	ui.set_meta("chemistry_selection",{"profile":profile,"partner":target})
	ui.call("_set_profile_tab","CHEMISTRY")

static func stat(parent: Control,title: String,value: String) -> void:
	var box:=panel(parent,LINE,5)
	label(box,title,10,MUTED)
	label(box,value,17)

static func effect(parent: Control,title: String,value: String,description: String,color: Color,id: String) -> void:
	var line:=row(parent,8)
	var text:=stack(line,1)
	label(text,title,16)
	label(text,description,14,MUTED,true)
	var number:=label(line,value,19,color)
	number.name=id
	number.vertical_alignment=VERTICAL_ALIGNMENT_CENTER

static func build(ui,parent: Control,p: Dictionary) -> void:
	var c: Dictionary=ui.career
	var id:=Chemistry.identity(c,p)
	var candidates:=entries(ui,p)
	var choice: Dictionary={}
	var selected:=0
	var memory: Variant=ui.get_meta("chemistry_selection",{})
	if memory is Dictionary and str(memory.get("profile",""))==id:
		for i in range(candidates.size()):
			if candidates[i]["id"]==memory.get("partner",""):
				selected=i
				break
	if not candidates.is_empty(): choice=candidates[selected]
	var record: Array=choice.get("record",[])
	var score:=float(choice.get("score",50.0))
	var color:=tint(score)
	var factor:=Chemistry.factor(score)
	var relative:=(factor-1.0)*100.0
	# Ten unordered pairs make up a five-player team's mean.
	var cohesion:=(score-Chemistry.NEUTRAL)/10.0*0.0025*100.0
	var hero:=panel(parent,color,16)
	var top:=row(hero,18)
	var portraits:=row(top,4)
	portraits.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	portraits.add_child(Art.view(Art.account_avatar(c,str(p["id"])),Vector2(68,68)))
	if not choice.is_empty():
		portraits.add_child(Art.view(Art.account_avatar(c,"you" if choice.get("mine",false) else str(choice["id"])),Vector2(68,68)))
	var info:=stack(top,2)
	label(info,"СЫГРАННОСТЬ  /  5×5",11,HUD.ORANGE)
	var pair_text:=str(p.get("name","Вы"))
	if not choice.is_empty(): pair_text+="  ×  "+("Ты" if choice.get("mine",false) else str(choice["name"]))
	label(info,pair_text,24,WHITE,true)
	var state:="Нет совместных карт" if record.is_empty() else ("Хорошая сыгранность" if relative>0.025 else ("Слабая сыгранность" if relative< -0.025 else "Нейтральная"))
	label(info,state+" · "+"50 — нейтрально",12,color)
	if not choice.is_empty():
		var link: Button=ui._profile_button("you" if choice.get("mine",false) else str(choice["id"]),"Профиль партнёра ↗",22,0)
		link.name="ChemistrySelectedProfile"
		link.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		link.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		top.add_child(link)
	var scorebox:=VBoxContainer.new()
	scorebox.add_theme_constant_override("separation",2)
	scorebox.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	top.add_child(scorebox)
	var value:=label(scorebox,"%.1f / 100"%score,32,color)
	value.name="ChemistryScore"
	var gauge:=ProgressBar.new()
	gauge.custom_minimum_size=Vector2(145,6)
	gauge.min_value=0
	gauge.max_value=100
	gauge.value=score
	gauge.show_percentage=false
	gauge.add_theme_stylebox_override("background",UI.surface(Color("#0c141e"),LINE,3))
	gauge.add_theme_stylebox_override("fill",UI.surface(color,color,3))
	scorebox.add_child(gauge)

	# The compact screen retains its existing navigation; desktop adds a real top-pair strip.
	var workspace:=UI.workspace_size(ui)
	if workspace.x>=1200 and workspace.y>=700:
		var leaders: Array=candidates.filter(func(x): return not x["record"].is_empty())
		leaders.sort_custom(func(a,b): return float(a["score"])>float(b["score"]))
		if not leaders.is_empty():
			var showcase:=panel(parent)
			label(showcase,"ЛУЧШИЕ СВЯЗКИ",12,HUD.ORANGE)
			showcase.name="ChemistryTopDuos"
			var cards:=HFlowContainer.new()
			cards.add_theme_constant_override("h_separation",7)
			cards.add_theme_constant_override("v_separation",7)
			showcase.add_child(cards)
			for item in leaders.slice(0,3):
				var duo:=panel(cards,tint(float(item["score"])),4)
				duo.add_theme_constant_override("separation",3)
				var link: Button=ui._profile_button("you" if item.get("mine",false) else str(item["id"]),str(item["name"]),26,0)
				(duo.get_parent() as Control).custom_minimum_size.x=160
				duo.add_child(link)
				var rec: Array=item["record"]
				var score_line:=row(duo,6)
				label(score_line,"%.1f / 100"%float(item["score"]),18,tint(float(item["score"]))).size_flags_horizontal=Control.SIZE_EXPAND_FILL
				label(score_line,"%d карт · %.0f%% побед"%[int(rec[0]),100.0*float(rec[1])/maxi(1,int(rec[0]))],11,MUTED).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
				Finish.percent_meter(duo,float(item["score"]),tint(float(item["score"])))
	var columns:=BoxContainer.new()
	columns.add_theme_constant_override("separation",14)
	parent.add_child(columns)
	columns.resized.connect(func(): columns.vertical=columns.size.x<1080 or preload("res://scripts/faceit_profile_dossier.gd").readable_width(columns)<990)
	var left:=panel(columns,LINE,16)
	(left.get_parent() as Control).size_flags_stretch_ratio=1.35
	label(left,"ВЛИЯНИЕ НА МАТЧ",14,ACCENT)
	effect(left,"Размены","%+.1f%%"%relative,"Вес пары при размене; шанс зависит от всех живых союзников.",color,"ChemistryTradeEffect")
	effect(left,"Помощь гранатами","%+.1f%%"%relative,"Относительная поправка к шансу помощи этого партнёра.",color,"ChemistryUtilityEffect")
	effect(left,"Координация команды","%+.2f п.п."%cohesion if ui.ui_language=="ru" else "%+.2f pp"%cohesion,"Вклад одной пары в начальную координацию 5×5 до ограничений.",color,"ChemistryTeamEffect")
	effect(left,"Выбор партнёра для ассиста","%+.1f%%"%relative,"Вес партнёра при выборе обычного ассистента, не итоговая вероятность.",color,"ChemistryAssistEffect")
	label(left,"Не повышает напрямую AIM, урон или ELO.",11,MUTED,true)

	var right:=panel(columns,LINE,16)
	label(right,"СОВМЕСТНЫЕ РЕЗУЛЬТАТЫ",14,ACCENT)
	var metrics:=row(right,5)
	var maps:=int(record[0]) if not record.is_empty() else 0
	stat(metrics,"Карты",str(maps))
	stat(metrics,"Размены",str(int(record[2])) if maps>0 else "0")
	stat(metrics,"Ассисты",str(int(record[3])) if maps>0 else "0")
	var summary:="Нет записанных совместных матчей."
	if maps>0:
		summary="Процент побед: %.0f%% · последняя карта: %d дн. назад"%[100.0*float(record[1])/maps,maxi(0,int(c.get("day",1))-int(record[5]))]
	label(right,summary,11,MUTED,true)
	label(right,"ИГРОВЫЕ ПАРТНЁРЫ",12,ACCENT)
	if candidates.is_empty():
		label(right,"Сыграй совместные матчи, чтобы появились игровые связи.",13,MUTED,true)
	else:
		var limit:=3
		var page:=floori(float(selected)/limit)
		var first:=page*limit
		var last:=mini(first+limit,candidates.size())
		var nav:=row(right)
		var prev:=button(nav,"←","ChemistryPrev",select.bind(ui,id,str(candidates[maxi(0,first-limit)]["id"])))
		prev.disabled=page==0
		var position:=label(nav,"%d / %d"%[page+1,ceili(float(candidates.size())/limit)],11,MUTED)
		position.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		position.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		position.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		var next:=button(nav,"→","ChemistryNext",select.bind(ui,id,str(candidates[mini(last,candidates.size()-1)]["id"])))
		next.disabled=last>=candidates.size()
		for i in range(first,last):
			var item: Dictionary=candidates[i]
			var nickname: String="С тобой" if item.get("mine",false) else str(item["name"])
			var elo:=int(item.get("elo",650))
			var b:=button(right,"","ChemistryPartner_%d"%i,select.bind(ui,id,str(item["id"])),i==selected)
			b.custom_minimum_size.y=UI.PLAYER_CARD_HEIGHT
			b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			var content:=HBoxContainer.new()
			b.add_child(content)
			content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			content.offset_left=8
			content.offset_right=-8
			content.offset_top=6
			content.offset_bottom=-6
			content.add_theme_constant_override("separation",8)
			var avatar:=Art.view(Art.account_avatar(c,"you" if item.get("mine",false) else str(item["id"])),Vector2(UI.LIST_AVATAR,UI.LIST_AVATAR))
			content.add_child(avatar)
			content.add_child(LevelBadge.make(elo,ui.ui_language=="ru"))
			var details:=stack(content,2)
			var nick:=label(details,nickname,14,ACCENT if i==selected else WHITE)
			nick.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			var person: Dictionary = c if item.get("mine",false) else World.profile(c,str(item["id"]))
			var sub := label(details,AgeUI.append_caption("%d ELO"%elo,person,int(c.get("day",1)),ui.ui_language),12,MUTED)
			sub.name="ChemistryPartnerAge"
			sub.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			var chemistry:=label(content,"%.1f"%float(item["score"]),16,tint(float(item["score"])))
			chemistry.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			_ignore_mouse(content)
			b.tooltip_text=AgeUI.append_caption("%s · LVL %d · %d ELO · %.1f"%[nickname,LevelBadge.level(elo),elo,float(item["score"])],person,int(c.get("day",1)),ui.ui_language)

	label(parent,"Сыгранность зависит от разменов, помощи и результатов. Пары с низкой сыгранностью реже играют вместе. После 30 дней без совместных игр показатель постепенно возвращается к 50.",11,MUTED,true)
