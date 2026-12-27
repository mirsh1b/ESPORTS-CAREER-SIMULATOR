extends "res://scripts/link_sections/kit.gd"

const AccountsModule = preload("res://scripts/link_sections/accounts.gd")
const Calendar = preload("res://scripts/link_sections/calendar.gd")
const Feed = preload("res://scripts/link_sections/feed.gd")
const Metrics = preload("res://scripts/link_sections/metrics.gd")
const Relationships = preload("res://scripts/link_sections/relationships.gd")
const Timeline = preload("res://scripts/link_sections/timeline.gd")

# Public identity hub: never disclose hidden FACEIT aliases or private connections.
# Cosmetic defaults are tied to the stable LINK person, never a FACEIT slot,
# account nickname, hidden personality attribute or simulation RNG.
static func _npc_profile_look(person: Dictionary,id: String) -> Vector2i:
	var appearance := LinkIdentity.appearance(person,id)
	return Vector2i(int(appearance["accent"]),int(appearance["banner"]))

# Public highlights are facts, not invented personality traits or presence.
static func _identity_highlights(ui,parent: Control,id: String) -> void:
	var c: Dictionary=ui.career
	var honors: Dictionary=c.get("annual_awards",{}).get("honors",{}).get(id,{})
	var aim: Dictionary=c.get("aim_hub",{})
	var duels: Dictionary=aim if id=="you" else aim.get("npc_stats",{}).get(id,{})
	var items: Array=[]
	for entry in [["HLTV #1",honors.get("number_one",0),Color("#efc36c")],["HLTV TOP 20",honors.get("top20",0),Color("#79b5e8")],["MVP",honors.get("mvps",0),Color("#eaa1cb")],["Титулы PRO",honors.get("titles",0),Color("#efc36c")],["Кубки AIM",duels.get("titles" if id=="you" else "cup_titles",0),PURPLE]]:
		if (entry[1] is int or entry[1] is float) and is_finite(float(entry[1])) and int(entry[1])>0: items.append(entry)
	if items.is_empty(): return
	var highlights := HFlowContainer.new()
	highlights.name="LinkPublicHighlights"
	highlights.add_theme_constant_override("h_separation",6)
	highlights.add_theme_constant_override("v_separation",5)
	parent.add_child(highlights)
	for entry in items.slice(0,3):
		chip(highlights,str(entry[0])+" · ×"+str(int(entry[1])),entry[2])

# Use the same read-only game-calendar age for every real LINK identity.
static func _identity_age_header(ui,parent: Control,person: Dictionary,node_name: String,accent: Color) -> void:
	var day := int(ui.career.get("day",1))
	var language := str(ui.ui_language)
	var badge := AgeUI.chip(parent,person,day,language,accent,14)
	if badge==null:
		badge=label(parent,"Возраст не указан",12,MUTED)
		badge.tooltip_text="В сохранении нет подтверждённых данных о возрасте."
	badge.name=node_name

static func _club_identity_card(ui,parent: Control,tag: String,accent: Color) -> void:
	if not ClubBadge.known(tag): return
	var body:=AccountsModule._identity_card(parent,accent)
	body.name="LinkProfessionalClub"
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	body.add_child(row)
	row.add_child(ClubBadge.make(ui,tag,58.0))
	var copy:=VBoxContainer.new()
	copy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(copy)
	label(copy,"ПРОФЕССИОНАЛЬНАЯ ОРГАНИЗАЦИЯ" if ui.ui_language=="ru" else "PROFESSIONAL ORGANIZATION",11,accent)
	var name:=label(copy,ClubBadge.title(tag),22,INK)
	name.autowrap_mode=TextServer.AUTOWRAP_OFF
	name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	label(copy,ClubBadge.tier(tag)+" · CS2",13,MUTED)
	var action:=button(ui,body,"Открыть клуб ↗" if ui.ui_language=="ru" else "Open club ↗",Callable(ui,"_open_club_page").bind(tag),accent)
	action.disabled=ui.match_busy or ui.activity_busy or ui.planner_running or ui.room_open or ui.role_selecting or ui.dm_waiting

# One cover, shared by the public card and the live profile editor.
# The veil keeps the real, player-selected artwork behind legible text.
static func _profile_cover(hero: VBoxContainer, texture: Texture2D) -> TextureRect:
	var frame:=hero.get_parent() as PanelContainer
	var banner:=Art.view(texture,Vector2(0,104))
	banner.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	frame.add_child(banner)
	frame.move_child(banner,0)
	var shade:=GradientTexture2D.new()
	shade.width=256
	shade.height=1
	shade.gradient=Gradient.new()
	shade.gradient.offsets=PackedFloat32Array([0.0,0.42,0.67,1.0])
	shade.gradient.colors=PackedColorArray([Color("#252036f8"),Color("#1c1c2be8"),Color("#172031a8"),Color("#121a28f0")])
	var veil:=Art.view(shade,Vector2.ZERO)
	veil.stretch_mode=TextureRect.STRETCH_SCALE
	frame.add_child(veil)
	frame.move_child(veil,1)
	var inset:=MarginContainer.new()
	inset.add_theme_constant_override("margin_left",18)
	inset.add_theme_constant_override("margin_right",18)
	inset.add_theme_constant_override("margin_top",8)
	inset.add_theme_constant_override("margin_bottom",8)
	frame.add_child(inset)
	hero.reparent(inset)
	hero.alignment=BoxContainer.ALIGNMENT_CENTER
	return banner

static func _profile_views(ui,parent: Control,id: String,choices: Array,back: Button=null) -> Dictionary:
	var views:={}
	var bar:=Desk.v(parent,6)
	if back!=null:
		back.reparent(bar)
		Desk.action(back,false,"BACK",184)
		back.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		back.custom_minimum_size.y=43
	var key:="LinkOwnView" if id=="you" else "LinkGuestView"
	var saved: Dictionary=ui.get_meta(key,{})
	for item in choices:
		var pane:=Desk.v(parent,12)
		pane.name="LinkProfilePane"+str(item[0])
		views[item[0]]=pane
	var current:=str(saved.get("view","Overview")) if saved.get("person","")==id else "Overview"
	if not views.has(current): current="Overview"
	var switch:=func(selected: String):
		for k in views: views[k].visible=k==selected
		ui.set_meta(key,{"person":id,"view":selected})
	for k in views: views[k].visible=k==current
	var tabs:=Desk.tabs(bar,"LinkProfile",choices,current,switch,true)
	tabs.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return views

# The calendar walks up to ninety days of public records. Avoid doing that
# on every DM/profile hop when the activity view has never been opened.
static func _activity_view(ui,pane: Control,id: String,p: Dictionary) -> void:
	var render:=func():
		if not pane.is_visible_in_tree() or pane.get_child_count()!=0: return
		var sections:=_profile_split(ui,pane,1.15)
		Calendar._activity_calendar(ui,sections[0],id,p)
		Feed._activity_feed(ui,sections[1],id,p)
	pane.visibility_changed.connect(render)
	render.call()

# Hidden tabs must not resolve the entire contact network or career on
# every profile visit. Capture only the destination, never a permission grant.
static func _guest_tab(ui,pane: Control,id: String,section: String,accent: Color) -> void:
	var render:=func():
		if not pane.is_visible_in_tree() or pane.get_child_count()!=0: return
		if str(ui.get_meta("link_public_identity","you"))!=id or id.begins_with("npc_alt_"): return
		var p:=World.profile(ui.career,id)
		if p.is_empty() or str(p.get("id",""))!=id or bool(p.get("is_alias",false)): return
		var person:=Accounts.owner(ui.career,id)
		if person.is_empty(): person=p
		if bool(person.get("is_alias",false)): return
		match section:
			"People": _guest_people(ui,pane,id,p,person,accent)
			"Career": Timeline._career_view(ui,pane,id,p,person)
			"Compare": Timeline._comparison_card(ui,pane,id,p)
	pane.visibility_changed.connect(render)
	render.call()

static func _guest_people(ui,pane: Control,id: String,p: Dictionary,person: Dictionary,accent: Color) -> void:
	var people:=_profile_split(ui,pane,0.85)
	var connections: Control=people[0]
	var updates: Control=people[1]
	var nickname:=public_identity_name(person)
	if nickname.is_empty(): nickname="Неизвестный игрок"
	AccountsModule._disclosure_card(ui,connections,id,nickname)
	var remembered_disclosures := DisclosureMemory.history(ui.career,"you",id)
	if not remembered_disclosures.is_empty():
		var memory := AccountsModule._identity_card(connections,PURPLE)
		memory.name="LinkDisclosureMemory"
		label(memory,"Личная память",18,INK)
		label(memory,"Ранее узнанных связей с FACEIT: %d"%remembered_disclosures.size(),14,INK)
		label(memory,"Прошлое знание не даёт доступ к скрытым, проданным или отозванным аккаунтам.",12,MUTED)
	var public_uid:=LinkConnections.primary_uid(p) if LinkConnections.public_npc(ui.career,p) else ""
	Feed._profile_wall(ui,updates,id,person)
	Relationships._appearance_history_card(ui,updates,id,person)
	Relationships._public_friendships_card(ui,connections,id,person,accent)
	Relationships._relationship_card(ui,connections,id,accent)
	Relationships._congratulations_card(ui,updates,id,person,accent)
	Relationships._bio_history_card(ui,updates,id,person,public_uid,accent)

static func public_identity(ui,parent: Control,id: String) -> void:
	if id.begins_with("npc_alt_"): return
	var p := World.profile(ui.career,id)
	if p.is_empty() or bool(p.get("is_alias",false)): return
	var person := Accounts.owner(ui.career,id)
	if person.is_empty(): person=p
	if bool(person.get("is_alias",false)): return
	var back: Button
	if str(ui.get_meta("news_link_return",""))==id:
		back=button(ui,parent,"К новостям",func():
			ui.remove_meta("news_link_return")
			ui.remove_meta("link_public_identity")
			ui._open_career_page("NEWS"),PURPLE)
	elif str(ui.get_meta("character_platform_return_LINK",{}).get("id",""))==id:
		back=button(ui,parent,"Назад",func(): ui._return_from_character_platform("LINK",id),PURPLE)
	elif str(ui.get_meta("link_identity_origin",{}).get("id",""))==id:
		var origin_page := str(ui.get_meta("link_identity_origin",{}).get("page","SOCIAL"))
		var origin_tab:=str(ui.get_meta("link_identity_origin",{}).get("tab",""))
		var title: String={"LINK_DM":"К переписке","LINK_PEOPLE":"К поиску","GROUPS":"К группе","COMMUNITY":"В Classic","LINK_HQ":"В штаб"}.get(origin_tab,"Назад") if origin_page=="SOCIAL" else "Назад"
		back=button(ui,parent,title,func(): ui._back_from_link_identity(id),PURPLE)
		back.name="LinkIdentityBack"
	else:
		back=button(ui,parent,"Мой профиль",func(): ui._set_social_tab("LINK_PROFILE"),PURPLE)
	var look := _npc_profile_look(person,id)
	var accent: Color=LINK_ACCENTS[look.x]
	var hero := AccountsModule._identity_card(parent,accent)
	var appearance := LinkIdentity.appearance(person,id)
	var motif_index := int(appearance["motif"])
	_profile_cover(hero,AccountsModule._identity_banner(look.x,look.y,motif_index))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation",14)
	hero.add_child(top)
	var avatar_frame := PanelContainer.new()
	avatar_frame.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	avatar_frame.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var avatar_skin := style(Color("#151b28"),accent)
	avatar_skin.set_content_margin_all(3)
	avatar_skin.set_corner_radius_all(13)
	avatar_frame.add_theme_stylebox_override("panel",avatar_skin)
	top.add_child(avatar_frame)
	avatar_frame.add_child(LinkVisuals.avatar(Art.avatar(id),76))
	var info := VBoxContainer.new()
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top.add_child(info)
	var inbox=preload("res://scripts/link_private_inbox.gd")
	var status:=inbox.presence(ui.career,id)
	Desk.line(info,"●   "+ui._t(status),14,Desk.MINT if status in ["ONLINE","IN MATCH"] else Desk.DIM)
	var nickname := public_identity_name(person)
	if nickname.is_empty(): nickname="Неизвестный игрок"
	var public_name := label(info,nickname,25,INK)
	public_name.name="LinkPublicNickname"
	public_name.autowrap_mode=TextServer.AUTOWRAP_OFF
	public_name.clip_text=true
	public_name.custom_minimum_size.y=31
	public_name.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	public_name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	public_name.tooltip_text=nickname
	public_name.mouse_filter=Control.MOUSE_FILTER_PASS
	var staff_tag:=preload("res://scripts/club_staff.gd").staff_tag(person)
	var club_tag:=staff_tag if not staff_tag.is_empty() else ClubBadge.current(ui,id,true)
	ClubBadge.attach(ui,public_name,club_tag,ClubBadge.PROFILE_SIZE)
	_identity_age_header(ui,info,person,"LinkPublicAge",accent)
	var updated := int(appearance.get("updated",0))
	if updated>0 and updated<=int(ui.career.get("day",1)):
		var calendar = preload("res://scripts/career_calendar.gd")
		label(info,"Оформление обновлено"+" · "+calendar.date_text(updated),12,accent)
		var reason := str(appearance.get("reason",""))
		if reason=="AWARD": label(info,"После нового карьерного достижения",12,MUTED)
		elif reason=="TEAM": label(info,"После перехода в команду",12,MUTED)
	var actions:=HFlowContainer.new()
	actions.add_theme_constant_override("h_separation",8)
	actions.add_theme_constant_override("v_separation",7)
	actions.alignment=FlowContainer.ALIGNMENT_END
	actions.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	actions.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	top.add_child(actions)
	var reflow:=func():
		if not is_instance_valid(hero) or not is_instance_valid(actions) or not is_instance_valid(top) or hero.is_queued_for_deletion(): return
		var stacked:=hero.size.x<740.0
		if stacked and actions.get_parent()==top: actions.reparent(hero)
		elif not stacked and actions.get_parent()==hero: actions.reparent(top)
		actions.alignment=FlowContainer.ALIGNMENT_BEGIN if stacked else FlowContainer.ALIGNMENT_END
	hero.resized.connect(reflow)
	reflow.call()
	if id!="you" and not inbox.author(ui.career,id,true).is_empty():
		var own_state: Dictionary=inbox.existing_state(ui.career)
		var registered:=not LinkIdentity.player_author(ui.career.get("link_channels",{})).is_empty()
		var unavailable: bool=inbox.author(ui.career,id).is_empty() or id in own_state.get("blocked",[]) or id in own_state.get("muted",[])
		var compose:=button(ui,actions,"Переписка" if unavailable else ("Написать" if registered else "Открыть LINK"),Callable(ui,"_open_link_dm").bind(id),accent)
		compose.name="LinkProfileMessage"
		Desk.action(compose,true,"MESSAGES",164)
		if registered:
			var saved_contact: bool=id in own_state.get("contacts",[])
			var contact_button:=button(ui,actions,"Убрать из контактов" if saved_contact else "В контакты",func():
				if not AccountsModule._link_busy(ui) and inbox.set_contact(ui.career,id,not saved_contact): ui._save_faceit_social(),accent)
			contact_button.name="LinkProfileSaveContact"
			Desk.action(contact_button,false,"BOOKMARK",217 if saved_contact else 161)
			var can_save: bool=not id in own_state.get("blocked",[]) and not inbox.author(ui.career,id).is_empty()
			contact_button.disabled=contact_button.disabled or (not saved_contact and not can_save)
			contact_button.tooltip_text="Контакт LINK сохраняется при смене аккаунта FACEIT." if saved_contact or can_save else "Пользователь недоступен для добавления."
	Feed._feed_follow_button(ui,actions,id,accent)
	var views:=_profile_views(ui,parent,id,[["Overview","Обзор"],["People","Общение"],["Career","Карьера"],["Activity","Активность"],["Compare","Сравнение"]],back)
	var overview:=_profile_split(ui,views["Overview"],0.43)
	var about: Control=overview[0]
	var platforms: Control=overview[1]
	var club:=club_tag
	var club_display:=ClubBadge.title(club)
	_club_identity_card(ui,about,club,accent)
	var facts := _responsive_columns(ui,about,780.0,8)
	AccountsModule._identity_metric(facts,"КОМАНДА",club_display if not club.is_empty() else "Нет команды",accent)
	var language:=str(ui.ui_language)
	var role:=str(person.get("role",""))
	if not role in RoleUI.ROLES: role=str(person.get("preferred_role",""))
	var position:=RoleUI.title(role,language=="ru") if role in RoleUI.ROLES else "—"
	var role_value:=AccountsModule._identity_metric(facts,"РОЛЬ CS2",position if staff_tag.is_empty() else preload("res://scripts/club_staff.gd").job(person),RoleUI.ink(role) if staff_tag.is_empty() else accent)
	role_value.name="LinkPublicRole"
	AccountsModule._occupation_card(ui,about,person,club)
	_identity_highlights(ui,about,id)
	var status_api = preload("res://scripts/link_profile_status.gd")
	var live_bio := status_api.current(person,id,int(ui.career.get("day",1)))
	# One synchronous ownership snapshot for this view only. Deferred tabs
	# read the current account and permissions on first display.
	var platform_verification := LinkConnections.visibility_snapshot(ui.career)
	var published := LinkConnections.public_npc(ui.career,p,platform_verification)
	var public_uid := LinkConnections.primary_uid(p) if published else ""
	if not live_bio.is_empty() and status_api.visible_status(live_bio,public_uid):
		var quote := panel(about,Desk.SURFACE)
		var quote_skin := style(Desk.SURFACE,Desk.LINE.lerp(accent,0.16))
		quote_skin.border_width_left=3
		quote.get_parent().add_theme_stylebox_override("panel",quote_skin)
		label(quote,"О СЕБЕ",12,accent)
		var status_text := label(quote,str(live_bio.get("ru" if ui.ui_language=="ru" else "en","")),16,INK)
		status_text.name="LinkNpcLiveBio"
		var bio_calendar = preload("res://scripts/career_calendar.gd")
		var bio_detail := str(live_bio.get("detail",""))
		label(quote,"Обновлено"+" · "+bio_calendar.date_text(int(live_bio["day"]))+(" · "+bio_detail if not bio_detail.is_empty() else ""),12,MUTED)
		chip(quote,Relationships._bio_topic_label(ui,str(live_bio["topic"])),accent)

	var remembered_disclosures := DisclosureMemory.history(ui.career,"you",id)
	var primary_visible := LinkConnections.npc_visible(ui.career,p,"you",platform_verification)
	var disclosed_alts := LinkConnections.visible_npc_alts(ui.career,id,"you",platform_verification)
	var cards:=_responsive_columns(ui,platforms,1580.0,10)
	cards.name="LinkPlatformCards"
	var face:=AccountsModule._platform_card(cards,"faceit","FACEIT","Соревновательный режим · 5×5",Color("#ff9454"),Color("#241f21"))
	face.get_parent().size_flags_stretch_ratio=1.12
	if primary_visible:
		chip(face,"Публичная привязка" if published else "Раскрыт вам лично",CYAN if published else PURPLE)
		var face_rating: Variant=p.get("elo",null)
		var rating_row := HBoxContainer.new()
		face.add_child(rating_row)
		if (face_rating is int or face_rating is float) and int(face_rating)>=100:
			rating_row.add_child(load("res://scripts/faceit_level_badge.gd").make(int(face_rating),ui.ui_language=="ru",32.0))
		Desk.line(rating_row,"%d ELO"%int(face_rating) if face_rating is int or face_rating is float else "— ELO",26,INK,false)
		var peak := int(p.get("peak_elo",0))
		if peak<100 and not p.has("faceit_account_payload"):
			peak=int(p.get("career_life",{}).get("peak_elo",0))
		var season: Dictionary=ui.career.get("faceit_season",{})
		var baseline := int(season.get("npc_start",{}).get(id,0)) if int(season.get("number",0))==Rules.season_number(ui.career) else 0
		AccountsModule._faceit_microstats(ui,face,p,maxi(peak,int(p.get("elo",0))),baseline)
		AccountsModule._platform_action(ui,face,"Открыть FACEIT ↗",Callable(ui,"_faceit_open_platform_profile").bind(id),Color("#ff864b"))
		AccountsModule._disclosure_memory_action(ui,face,id,id,LinkConnections.primary_uid(p),remembered_disclosures)
	if not disclosed_alts.is_empty():
		label(face,"Раскрытые аккаунты",15,INK)
		for alt in disclosed_alts:
			var account_card := AccountsModule._identity_card(face,Color("#ff864b"))
			var is_public := bool(alt.get("public",false))
			chip(account_card,"Публичный аккаунт" if is_public else "Раскрыт вам лично",CYAN if is_public else PURPLE)
			label(account_card,str(alt["name"]),19,INK)
			var account_stats := HBoxContainer.new()
			account_card.add_child(account_stats)
			account_stats.add_child(load("res://scripts/faceit_level_badge.gd").make(int(alt["elo"]),ui.ui_language=="ru",28.0))
			Desk.line(account_stats,"%d ELO · "%int(alt["elo"])+"%d матчей"%int(alt["matches"]),15,INK)
			AccountsModule._platform_action(ui,account_card,"Открыть аккаунт ↗",Callable(ui,"_faceit_open_platform_profile").bind(str(alt["slot"]),str(alt["uid"])),Color("#ff864b"))
			AccountsModule._disclosure_memory_action(ui,face,id,str(alt["slot"]),str(alt["uid"]),remembered_disclosures)
	elif not primary_visible:
		Metrics._platform_empty(ui,face,"Нет доступной привязки","Здесь появятся только публичные или лично раскрытые аккаунты FACEIT.",Color("#ff864b"))
	Metrics._mode_connections(ui,cards,id,p)
	Relationships._ambition_card(ui,about,id,person,accent)
	for section in ["People","Career","Compare"]:
		_guest_tab(ui,views[section],id,section,accent)
	_activity_view(ui,views["Activity"],id,p)
	var bio_data: Dictionary=load("res://scripts/player_bio.gd").describe(p,str(ui.ui_language))
	var bio_text := str(bio_data.get("text","")).strip_edges()
	if not bio_text.is_empty() and str(bio_data.get("kind",""))!="PRIVATE":
		var biography := AccountsModule._identity_card(about,accent)
		label(biography,"О личности",22,INK)
		var historical := str(bio_data.get("kind",""))=="VERIFIED"
		chip(biography,"Историческая справка" if historical else "Игровая биография",accent)
		label(biography,bio_text,14,INK)
		if historical:
			label(biography,"История до начала карьеры не определяет текущую команду в симуляции.",12,MUTED)
