extends "res://scripts/faceit_ui/kit.gd"

const AttributesModule = preload("res://scripts/faceit_ui/attributes.gd")

static func _life_profile(ui, parent: Control, p: Dictionary) -> void:
	var life: Dictionary = p.get("career_life", {})
	if life.is_empty():
		return
	var day := int(ui.career["day"])
	var development := Attributes.ensure(p)
	var years := Attributes.age_on_day(development,int(p.get("retired_day",day)))
	var club := str(life["club"])
	var mix_id := str(life["mix"])
	var world: Dictionary = ui.career.get("living_world", {})
	var mix: Dictionary = world.get("mixes", {}).get(mix_id, {})
	var current := club if not club.is_empty() else str(mix.get("name", "FREE AGENT"))
	var card: VBoxContainer = ui._card(parent, "КАРЬЕРА ИГРОКА", "ПОСТОЯННЫЙ ID / НЕЗАВИСИМАЯ КАРЬЕРА", 0)
	card.add_child(ui._label(ui._t("%d years  ·  %s  ·  Form %.1f / 100  ·  Peak Elo %d") % [years, current, float(Form.ensure(p)["form"]), int(life["peak_elo"])], 13, WHITE, true))
	card.add_child(ui._label(ui._t("Training days %d  ·  Pro maps %d  ·  Pro wins %d") % [int(life["training"]), int(life["pro_maps"]), int(life["pro_wins"])], 13, MUTED, false))
	AttributesModule.pro_game_panel(ui,card,development)
	if int(life["pro_maps"]) > 0:
		card.add_child(ui._label(ui._t("Professional rating %.2f") % (float(life["pro_rating_sum"]) / float(life["pro_maps"])), 13, MUTED, false))
	if not life["offer"].is_empty():
		card.add_child(ui._label(ui._t("Contract offer: %s") % life["offer"]["club"], 13, GREEN, true))
	var ru: bool = ui.ui_language=="ru"
	if not p.has("retired_day"):
		var focus := Activity.training_focus(p,day)
		var focus_text: String = (["Низкая","Обычная","Высокая"] if ru else ["Low","Normal","High"])[focus+1]
		var prospect := Attributes.prospect_kind(p)
		if not prospect.is_empty():
			ui._add_prospect_badge(card,prospect)
			match Attributes.prospect_phase(p,day):
				"SETBACK": focus_text = "Кризис мотивации" if ru else "Career slump"
				"FOCUSED": focus_text = "Серьёзно тренируется" if ru else "Highly focused"
		card.add_child(ui._label(("Текущая мотивация: " if ru else "Current training focus: ")+str(focus_text),13,MUTED,false))
	var contacts: Array = life.get("social_bonds",{}).keys()
	for id in life.get("relations",{}):
		if not contacts.has(id): contacts.append(id)
	var rows: Array = []
	for id in contacts:
		var other := World.profile(ui.career,str(id))
		if other.is_empty(): continue
		var bond := NPCRelationships.bond(p,other)
		var rank := 300 if bond["status"]=="FRIEND" else (200 if bond["status"]=="FORMER" else 0)
		if rank==0 and int(bond["games"])==0 and int(bond["tension"])<20: continue
		rows.append({"id":str(id),"name":str(other["name"]),"bond":bond,"rank":rank+int(bond["trust"])})
	rows.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		return int(a["rank"])>int(b["rank"]) if a["rank"]!=b["rank"] else str(a["id"])<str(b["id"]))
	if not rows.is_empty():
		card.add_child(ui._label("ДРУЗЬЯ И ЗНАКОМЫЕ" if ru else "FRIENDS AND CONTACTS",15,WHITE,true))
	for entry in rows:
		var bond: Dictionary=entry["bond"]
		var row := VBoxContainer.new()
		card.add_child(row)
		var state := str(bond["status"])
		var status := ("Друг" if ru else "Friend") if state=="FRIEND" else (("Бывший друг" if ru else "Former friend") if state=="FORMER" else ("Знакомый" if ru else "Contact"))
		if state=="FRIEND" and int(bond["trust"])>=80: status="Близкий друг" if ru else "Close friend"
		var link: Button=ui._button(str(entry["name"])+" · "+ui._t(status),Callable(ui,"_open_profile").bind(str(entry["id"]),"CAREER"),false)
		link.name="NPCBond_"+str(entry["id"])
		link.alignment=HORIZONTAL_ALIGNMENT_LEFT
		row.add_child(link)
		row.add_child(ui._label(("Доверие %d/100 · Напряжение %d/100 · Карт в пати %d" if ru else "Trust %d/100 · Tension %d/100 · Party maps %d")%[int(bond["trust"]),int(bond["tension"]),int(bond["games"])],12,MUTED,false))
	for event in life["events"].slice(0, 5):
		card.add_child(ui._label(ui._t("DAY %d  ·  %s") % [int(event["day"]), RuntimeUI.event_text(str(event["text"]),ui.ui_language)], 12, MUTED, false))

# Public, account-scoped connection directory. Never resolve a hidden account
# into its owner identity, or turn pending invitations into friendships.
static func _profile_friend_ids(ui,id: String) -> Array:
	var team_ids: Array=World.team_friend_ids(ui.career,id)
	var raw: Array=Rules.social(ui.career)["friends"].duplicate() if id=="you" else World.public_npc_friends(ui.career,id)
	for member in team_ids:
		if not raw.has(member): raw.append(member)
	var unique := {}
	for member in raw:
		var key := str(member)
		if key.is_empty() or key==id: continue
		if id=="you" and not Rules.is_friend(ui.career,key) and not team_ids.has(key): continue
		if key=="you" and Rules.is_blocked(ui.career,id): continue
		if key=="you" and not Rules.is_friend(ui.career,id) and not team_ids.has("you"): continue
		unique[key]=true
	if id!="you" and (Rules.is_friend(ui.career,id) or team_ids.has("you")): unique["you"]=true
	return unique.keys()

static func _connection_loc(_ui,ru: String,_en: String) -> String:
	return ru

static func _connection_style(ui,bg: Color,edge: Color,radius: int=8,pad: int=8) -> StyleBoxFlat:
	var skin := StyleBoxFlat.new()
	skin.bg_color=ConnectionPalette.faceit_surface(bg) if ui.faceit_workspace else bg
	skin.border_color=ConnectionPalette.faceit_surface(edge) if ui.faceit_workspace else edge
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(radius)
	skin.set_content_margin_all(pad)
	return skin

static func _connection_chip(ui,parent: Control,caption: String,tint: Color,tooltip: String = "") -> void:
	var chip := PanelContainer.new()
	chip.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	chip.tooltip_text=tooltip
	chip.add_theme_stylebox_override("panel",_connection_style(ui,tint.darkened(0.82),tint.darkened(0.42),6,4))
	var label: Label=ui._label(caption,10,tint,true)
	label.autowrap_mode=TextServer.AUTOWRAP_OFF
	chip.add_child(label)
	parent.add_child(chip)

static func _connection_button(ui,b: Button,tint: Color,active: bool=false) -> void:
	b.add_theme_stylebox_override("normal",_connection_style(ui,Color("#233448").lerp(tint,0.12) if active else Color("#162331"),tint if active else Color("#304252"),7,7))
	b.add_theme_stylebox_override("hover",_connection_style(ui,Color("#263747"),tint,7,7))
	b.add_theme_stylebox_override("pressed",_connection_style(ui,Color("#29414d"),tint,7,7))
	b.add_theme_stylebox_override("hover_pressed",_connection_style(ui,Color("#29414d"),tint,7,7))
	var focus := _connection_style(ui,Color.TRANSPARENT,tint,7,0)
	focus.draw_center=false
	b.add_theme_stylebox_override("focus",focus)
	b.add_theme_color_override("font_color",WHITE)
	b.add_theme_color_override("font_hover_color",WHITE)
	b.add_theme_color_override("font_pressed_color",WHITE)
	b.custom_minimum_size.y=42
	b.clip_text=false
	b.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	b.add_theme_font_size_override("font_size",18)
	b.add_theme_font_override("font",preload("res://scripts/ui_text_readability.gd").overlay_font(true))
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND

static func _connection_snapshot(ui,id: String,kind: String) -> Dictionary:
	var edges: Dictionary=Rules.Followers.graph(ui.career).get(Rules.Followers.key(ui.career,id),{}) if kind=="FOLLOWERS" else {}
	var ids: Array=edges.keys() if kind=="FOLLOWERS" else _profile_friend_ids(ui,id)
	var visible: Array=[]
	var hidden:=0
	var seen: Dictionary={}
	var my_friends: Dictionary={}
	var own_social: Dictionary=Rules.social(ui.career) if Accounts.signed_in(ui.career) else {}
	var team_ids: Array=World.current_team_friend_ids(ui.career,id)
	var current_user_team_ids: Array=[]
	var former_user_team_ids: Array=[]
	if Accounts.signed_in(ui.career):
		current_user_team_ids=World.current_team_friend_ids(ui.career,"you")
		var saved_team_ids: Variant=own_social.get("team_friends",[])
		if saved_team_ids is Array:
			for saved_team_id in saved_team_ids:
				var former_id := str(saved_team_id)
				if not former_id.is_empty() and not current_user_team_ids.has(former_id) and not Rules.is_blocked(ui.career,former_id):
					former_user_team_ids.append(former_id)
		for friend in own_social["friends"]:
			if not Rules.is_blocked(ui.career,str(friend)): my_friends[str(friend)]=true
		for friend in World.team_friend_ids(ui.career,"you"):
			if not Rules.is_blocked(ui.career,str(friend)): my_friends[str(friend)]=true
	for raw in ids:
		var account := str(raw)
		var target := account
		if account.begins_with("you:"):
			if account!=Rules.Followers.key(ui.career,"you") or not Accounts.signed_in(ui.career):
				hidden+=1
				continue
			target="you"
		elif account=="you" and not Accounts.signed_in(ui.career):
			hidden+=1
			continue
		if seen.has(target): continue
		var p := World.profile(ui.career,target)
		if p.is_empty():
			hidden+=1
			continue
		seen[target]=true
		var entry: Dictionary={"id":target,"name":str(p.get("name","—")),"elo":int(p.get("elo",0)),"since":int(edges.get(raw,0)),"role":str(p.get("preferred_role","")),"known":my_friends.has(target),"teammate":team_ids.has(target),"former_teammate":former_user_team_ids.has(target),"following":Accounts.signed_in(ui.career) and Rules.Followers.follows(ui.career,Rules.Followers.key(ui.career,target),Rules.Followers.key(ui.career,"you"))}
		if Accounts.signed_in(ui.career) and my_friends.has(target):
			var friendship := Dialogue.friendship(ui.career,own_social,target)
			entry["friend_level"] = int(friendship.get("level",1))
			entry["friend_days"] = int(friendship.get("days",0))
			entry["friend_matches"] = int(friendship.get("matches",0))
			entry["friend_trust"] = int(Dialogue.bond(own_social,target).get("trust",40))
		visible.append(entry)
	visible.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if kind=="FOLLOWERS" and int(a["since"])!=int(b["since"]): return int(a["since"])>int(b["since"])
		return str(a["name"]).nocasecmp_to(str(b["name"]))<0 if str(a["name"]).nocasecmp_to(str(b["name"]))!=0 else str(a["id"])<str(b["id"]))
	return {"rows":visible,"hidden":hidden,"total":ids.size()}

static func _connection_row(ui,parent: Control,entry: Dictionary,kind: String,close: Callable,tint: Color) -> void:
	var id := str(entry["id"])
	var panel := PanelContainer.new()
	var skin := _connection_style(ui,Color("#152331"),Color("#293d4d"),8,8)
	skin.border_width_left=3
	var status := Rules.public_presence(ui.career,id,Rules.presence(ui.career,id,ui.party_ids)) if id!="you" else ""
	skin.border_color=presence_color(status).darkened(0.35) if not status.is_empty() else (ConnectionPalette.FACEIT_LINE if ui.faceit_workspace else Color("#344b5a"))
	panel.add_theme_stylebox_override("panel",skin)
	parent.add_child(panel)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",10)
	panel.add_child(line)
	line.add_child(Art.view(Art.account_avatar(ui.career,id),Vector2(48,48)))
	var info := VBoxContainer.new()
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation",2)
	line.add_child(info)
	var name_line := HBoxContainer.new()
	name_line.add_theme_constant_override("separation",6)
	info.add_child(name_line)
	var name_label: Label=ui._label("",17,WHITE,true)
	name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	name_label.text=str(entry["name"])
	name_label.tooltip_text=name_label.text
	name_label.autowrap_mode=TextServer.AUTOWRAP_OFF
	name_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	name_line.add_child(name_label)
	if bool(entry.get("teammate",false)):
		var team_hint := "Текущий профессиональный состав · автоматически добавлен в друзья FACEIT" if ui.ui_language=="ru" else "Current professional roster · automatic FACEIT friend"
		if bool(entry.get("known",false)):
			team_hint += (" · доверие %d/100" if ui.ui_language=="ru" else " · trust %d/100") % int(entry.get("friend_trust",40))
		_connection_chip(ui,name_line,"СОСТАВ · ДРУГ" if ui.ui_language=="ru" else "TEAM · FRIEND",Color("#83d5b5"),team_hint)
	elif bool(entry.get("former_teammate",false)):
		var former_hint := ("Раньше были в одном профессиональном составе; дружба сохранилась после трансфера · доверие %d/100" if ui.ui_language=="ru" else "Former professional teammates; friendship survived the transfer · trust %d/100") % int(entry.get("friend_trust",40))
		_connection_chip(ui,name_line,"БЫВШИЙ СОСТАВ" if ui.ui_language=="ru" else "FORMER TEAM",Color("#d6b27b"),former_hint)
	elif bool(entry.get("known",false)):
		var friend_hint := ("Уже в твоём списке друзей · доверие %d/100" if ui.ui_language=="ru" else "Already in your FACEIT friends list · trust %d/100") % int(entry.get("friend_trust",40))
		_connection_chip(ui,name_line,"ДРУГ" if ui.ui_language=="ru" else "FRIEND",Color("#83d5b5"),friend_hint)
	elif bool(entry.get("following",false)):
		_connection_chip(ui,name_line,"ПОДПИСКА" if ui.ui_language=="ru" else "FOLLOWING",tint)
	var sub := ("Твой аккаунт" if ui.ui_language=="ru" else "Your account") if id=="you" else presence_text(ui,id,status)
	var state_label: Label=ui._label(("●  " if not status.is_empty() else "")+sub,12,presence_color(status) if not status.is_empty() else MUTED,false)
	state_label.autowrap_mode=TextServer.AUTOWRAP_OFF
	state_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	info.add_child(state_label)
	var details := PackedStringArray()
	var role := str(entry.get("role",""))
	if not role.is_empty(): details.append(ui._t(role))
	if bool(entry.get("known",false)):
		var level_names := ["","Друг","Приятель","Близкий друг","Давний друг"] if ui.ui_language=="ru" else ["","Friend","Established friend","Close friend","Longtime friend"]
		var friend_level := clampi(int(entry.get("friend_level",1)),1,4)
		var friend_detail := "%s · %d дн. · %d матчей" % [level_names[friend_level],int(entry.get("friend_days",0)),int(entry.get("friend_matches",0))] if ui.ui_language=="ru" else "%s · %d days · %d matches" % [level_names[friend_level],int(entry.get("friend_days",0)),int(entry.get("friend_matches",0))]
		details.append(friend_detail)
	if kind=="FOLLOWERS" and int(entry["since"])>0:
		details.append(("С " if ui.ui_language=="ru" else "Since ")+BanCalendar.date_text(int(entry["since"])))
	if not details.is_empty():
		var detail: Label=ui._label(" · ".join(details),11,MUTED,false)
		detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		detail.clip_text=false
		detail.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		info.add_child(detail)
	var score := VBoxContainer.new()
	score.add_theme_constant_override("separation",1)
	score.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	line.add_child(score)
	var elo_label: Label=ui._label(str(entry["elo"]) if int(entry["elo"])>0 else "—",17,tint,true)
	elo_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	score.add_child(elo_label)
	var level: Label=ui._label("ELO · "+Rules.label(int(entry["elo"])) if int(entry["elo"])>0 else "ELO",11,MUTED,false)
	level.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	score.add_child(level)
	var open: Button=ui._button("Профиль ›" if ui.ui_language=="ru" else "Profile ›",func():
		if ui.match_busy or ui.activity_busy or ui.planner_running or ui.dm_waiting or ui.room_open or ui.role_selecting: return
		if World.profile(ui.career,id).is_empty(): return
		close.call()
		ui.set_meta("ProfileATTRIBUTESView",0)
		ui.set_meta("ProfileFACEITView",0)
		ui._open_profile(id),false)
	_connection_button(ui,open,tint)
	open.custom_minimum_size.x=136
	open.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	line.add_child(open)

static func _connection_render(ui,body: VBoxContainer,scroll: ScrollContainer,entries: Array,search: LineEdit,page: int,count: Label,previous: Button,next: Button,kind: String,close: Callable,tint: Color,sort_mode: int,known: CheckButton) -> void:
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	var matches: Array=[]
	var needle := search.text.strip_edges().to_lower()
	for entry in entries:
		if known.button_pressed and not bool(entry.get("known",false)): continue
		if needle.is_empty() or str(entry["name"]).to_lower().contains(needle): matches.append(entry)
	if sort_mode==1:
		matches.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
			if int(a["elo"])!=int(b["elo"]): return int(a["elo"])>int(b["elo"])
			return str(a["id"])<str(b["id"]))
	elif sort_mode==2:
		matches.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
			var order := str(a["name"]).nocasecmp_to(str(b["name"]))
			return order<0 if order!=0 else str(a["id"])<str(b["id"]))
	var pages := maxi(1,ceili(float(matches.size())/12.0))
	var current := clampi(page,0,pages-1)
	body.set_meta("connection_page",current)
	previous.disabled=current==0
	next.disabled=current>=pages-1
	previous.visible=pages>1
	next.visible=pages>1
	count.text="%d–%d из %d"%[current*12+1,mini(matches.size(),(current+1)*12),matches.size()] if not matches.is_empty() else "Нет результатов"
	scroll.scroll_vertical=0
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body.alignment=BoxContainer.ALIGNMENT_CENTER if matches.is_empty() else BoxContainer.ALIGNMENT_BEGIN
	if matches.is_empty():
		var empty := PanelContainer.new()
		empty.add_theme_stylebox_override("panel",_connection_style(ui,Color("#142330"),Color("#2b3c4b"),9,18))
		body.add_child(empty)
		var filtered:=known.button_pressed and not entries.is_empty()
		var msg: Label=ui._label("Никого не найдено" if filtered or not needle.is_empty() else ("Пока нет доступных подписчиков" if kind=="FOLLOWERS" else "Пока нет доступных друзей"),15,MUTED,true)
		msg.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		msg.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var copy:=VBoxContainer.new()
		copy.add_theme_constant_override("separation",12)
		empty.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		empty.custom_minimum_size.x=minf(445,ui.get_viewport_rect().size.x*0.8)
		empty.add_child(copy)
		copy.add_child(msg)
		if filtered or not needle.is_empty():
			var clear:=Button.new()
			clear.text="Сбросить фильтры" if filtered else "Очистить поиск"
			_connection_button(ui,clear,tint)
			clear.pressed.connect(func():
				search.clear()
				if filtered: known.set_pressed_no_signal(false)
				search.text_changed.emit("")
				search.grab_focus())
			copy.add_child(clear)
		return
	for entry in matches.slice(current*12,(current+1)*12):
		_connection_row(ui,body,entry,kind,close,tint)

static func _open_connections(ui,id: String,kind: String) -> void:
	if is_instance_valid(ui.get_node_or_null("ProfileConnections")): return
	var owner := World.profile(ui.career,id)
	if owner.is_empty(): return
	var snapshots := {"FOLLOWERS":_connection_snapshot(ui,id,"FOLLOWERS"),"FRIENDS":_connection_snapshot(ui,id,"FRIENDS")}
	var state := {"kind":kind}
	var tint := ConnectionPalette.FACEIT_ORANGE if ui.faceit_workspace else Color("#78c9c4")
	var window := Window.new()
	window.name="ProfileConnections"
	window.title="Социальные связи"
	window.borderless=true
	window.transparent_bg=true
	window.set_meta(&"decision_surface",true)
	window.transient=true
	window.exclusive=true
	window.visible=false
	ui.add_child(window)
	var close := func():
		window.hide()
		window.queue_free()
	window.close_requested.connect(close)
	window.window_input.connect(func(event: InputEvent):
		if event.is_action_pressed("ui_cancel"): close.call())
	var surface := PanelContainer.new()
	surface.add_theme_stylebox_override("panel",_connection_style(ui,Color("#0c1722"),Color("#355064"),10,16))
	window.add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation",10)
	surface.add_child(outer)
	var header := PanelContainer.new()
	var header_skin := _connection_style(ui,Color("#182b3b"),tint.darkened(0.45),9,12)
	header_skin.border_width_left=3
	header.add_theme_stylebox_override("panel",header_skin)
	outer.add_child(header)
	var hero := HBoxContainer.new()
	hero.add_theme_constant_override("separation",12)
	header.add_child(hero)
	hero.add_child(Art.view(Art.account_avatar(ui.career,id),Vector2(58,58)))
	var heading := VBoxContainer.new()
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	hero.add_child(heading)
	heading.add_child(ui._label("СОЦИАЛЬНЫЕ СВЯЗИ"+"  ·  FACEIT",12,tint,true))
	var owner_label: Label=ui._label("",21,WHITE,true)
	owner_label.text=str(owner.get("name","—"))
	owner_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	heading.add_child(owner_label)
	var total: Label=ui._label("",29,tint,true)
	hero.add_child(total)
	var switch_row := HBoxContainer.new()
	switch_row.add_theme_constant_override("separation",6)
	outer.add_child(switch_row)
	var tabs: Dictionary={}
	for tab in ["FOLLOWERS","FRIENDS"]:
		var tab_title := "Подписчики" if tab=="FOLLOWERS" else "Друзья"
		var tab_button := Button.new()
		tab_button.name="ConnectionsTab_"+tab
		tab_button.text="%s  ·  %d"%[tab_title,int(snapshots[tab]["total"])]
		tab_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tab_button.custom_minimum_size.y=38
		tabs[tab]=tab_button
		switch_row.add_child(tab_button)
	var filters := HFlowContainer.new()
	filters.add_theme_constant_override("h_separation",6)
	outer.add_child(filters)
	var search := LineEdit.new()
	search.name="ConnectionSearch"
	search.placeholder_text="Поиск по никнейму…"
	search.clear_button_enabled=true
	search.custom_minimum_size.y=42
	search.add_theme_stylebox_override("normal",_connection_style(ui,Color("#142432"),Color("#365061"),7,9))
	search.add_theme_stylebox_override("focus",_connection_style(ui,Color("#182c3b"),tint,7,9))
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	search.custom_minimum_size.x=150
	filters.add_child(search)
	var sorting := OptionButton.new()
	sorting.name="ConnectionSort"
	sorting.add_item("По умолчанию",0)
	sorting.add_item("По ELO",1)
	sorting.add_item("По имени",2)
	sorting.custom_minimum_size=Vector2(196,42)
	sorting.add_theme_stylebox_override("normal",_connection_style(ui,Color("#142432"),Color("#365061"),7,8))
	filters.add_child(sorting)
	var known := CheckButton.new()
	known.name="ConnectionKnownOnly"
	known.text="Мои друзья"
	known.visible=Accounts.signed_in(ui.career) and id!="you"
	filters.add_child(known)
	var note: Label=ui._label("",12,MUTED,false)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	outer.add_child(note)
	var scroll := ScrollContainer.new()
	scroll.name="ConnectionListScroll"
	scroll.follow_focus=true
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var body := VBoxContainer.new()
	body.name="ConnectionRows"
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",5)
	scroll.add_child(body)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation",6)
	outer.add_child(footer)
	var count: Label=ui._label("",12,MUTED,true)
	count.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	footer.add_child(count)
	var previous := Button.new()
	previous.text="‹ Назад"
	previous.custom_minimum_size.x=110
	_connection_button(ui,previous,tint)
	footer.add_child(previous)
	var next := Button.new()
	next.text="Далее ›"
	next.custom_minimum_size.x=110
	_connection_button(ui,next,tint)
	footer.add_child(next)
	var done: Button=ui._button("Закрыть",close,false)
	_connection_button(ui,done,tint,true)
	done.custom_minimum_size.x=142
	footer.add_child(done)
	var fit_tab:=func():
		var viewport:Vector2=ui.get_viewport_rect().size
		var rows:int=snapshots[state["kind"]]["rows"].size()
		var height:=clampi(320+rows*115,470,800)
		window.popup_centered(Vector2i(mini(875,int(viewport.x*0.94)),mini(height,int(viewport.y*0.91))))
	var render := func(page: int):
		var current_kind := str(state["kind"])
		var snapshot: Dictionary=snapshots[current_kind]
		total.text=str(snapshot["total"])
		note.visible=int(snapshot["hidden"])>0
		note.text="%d аккаунтов недоступны для просмотра."%int(snapshot["hidden"])
		for tab in tabs: _connection_button(ui,tabs[tab],tint,tab==current_kind)
		_connection_render(ui,body,scroll,snapshot["rows"],search,page,count,previous,next,current_kind,close,tint,sorting.get_selected_id(),known)
	for tab in tabs:
		tabs[tab].pressed.connect(func():
			state["kind"]=tab
			render.call(0)
			fit_tab.call())
	search.text_changed.connect(func(_value: String): render.call(0))
	sorting.item_selected.connect(func(_index: int): render.call(0))
	known.toggled.connect(func(_pressed: bool): render.call(0))
	previous.pressed.connect(func(): render.call(int(body.get_meta("connection_page",0))-1))
	next.pressed.connect(func(): render.call(int(body.get_meta("connection_page",0))+1))
	render.call(0)
	fit_tab.call()
