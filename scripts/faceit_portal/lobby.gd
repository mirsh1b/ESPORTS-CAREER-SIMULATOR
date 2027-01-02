extends "res://scripts/faceit_portal/kit.gd"

const Dossier=preload("res://scripts/faceit_profile_dossier.gd")

static func profile_banner(ui, profile: Dictionary, rank: int, club_tag: String = "", club_name: String = "", verification: Variant=null,passport: Control=null) -> void:
	var link_ui=load("res://scripts/link_sections.gd")
	var linked: bool=link_ui.faceit_connection(ui.career,profile,verification)
	var person_visible: bool=str(profile["id"])=="you" or (linked and not profile.get("is_alias",false))
	if not person_visible:
		club_tag=""
		club_name=""
	var rail:=passport if passport!=null else ui.page_container as Control
	var frame:=PanelContainer.new()
	frame.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	rail.add_child(frame)
	var inset:=preload("res://scripts/ui_cover_panel.gd").mount(frame,ArtLoader.map_texture(ui,"MIRAGE"),Color("#19191b"),24,18)
	var banner:=BoxContainer.new()
	banner.name="FaceitProfileBanner"
	banner.add_theme_constant_override("separation",24)
	inset.add_child(banner)
	var portrait:=Art.view(Art.account_avatar(ui.career,str(profile["id"])),Vector2(152,152))
	if Special.is_identity(str(profile["id"])): portrait.name="EvilArthasAvatar"
	ProfileFinish.portrait(banner,portrait,Color("#ff742e"))
	portrait.get_parent().size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	var card:=Dossier.v(banner,8)
	card.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var age_wrap:=Dossier.h(card,12)
	age_wrap.name="ProfileIdentityDetails"
	var caption:=Dossier.line(age_wrap,"МОЙ ПРОФИЛЬ" if profile["id"]=="you" else "ПРОФИЛЬ ИГРОКА",15,Dossier.ORANGE,true)
	Dossier.natural(caption)
	caption.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	if person_visible:
		AgeUI.chip(age_wrap,profile,int(ui.career.get("day",1)),ui.ui_language,Color("#c5c6bf"),13)
		var nick:=ProfileName.add(ui,card,profile,str(profile["name"]),42,WHITE,460.0,"ProfileNickname",false)
		# Status/talent badges have their own row budget. Give a short
		# name its measured width before the HFlow decides to wrap.
		var nick_flow:=nick.get_parent() as HFlowContainer
		nick.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		var fit_nick:=func():
			if not is_instance_valid(nick) or nick_flow.size.x<=1: return
			var measured:=ceilf(nick.get_theme_font("font").get_string_size(nick.text,HORIZONTAL_ALIGNMENT_LEFT,-1,nick.get_theme_font_size("font_size")).x)
			var mark: float=ClubBadge.PROFILE_SIZE+ClubBadge.GAP if ClubBadge.known(club_tag) else 0
			nick.custom_minimum_size.x=minf(nick_flow.size.x,measured+mark+12.0)
		nick_flow.resized.connect(fit_nick)
		nick.theme_changed.connect(fit_nick,CONNECT_DEFERRED)
		fit_nick.call_deferred()
	else:
		var private_name:=Dossier.line(card,str(profile["name"]),32,Dossier.TEXT,true)
		private_name.name="ProfileNickname"
		private_name.tooltip_text=private_name.text
		private_name.mouse_filter=Control.MOUSE_FILTER_PASS
	var social:=Dossier.v(card,4)
	social.name="ProfileHudSocialSlot"
	if person_visible and Special.is_identity(str(profile["id"])):
		var signature:=Dossier.line(card,"♛ "+Special.profile_status(profile,int(ui.career.get("day",1)),ui.ui_language),12,Color("#e6bc7c"),true)
		signature.name="EvilArthasStatus"
	var rating:=PanelContainer.new()
	rating.add_theme_stylebox_override("panel",Dossier.skin(Color("#101012ed"),Color("#ffffff24"),20,14,12))
	rating.custom_minimum_size.x=356
	rating.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	banner.add_child(rating)
	var elo_box:=Dossier.v(rating,7)
	var rank_head:=Dossier.h(elo_box)
	var caption_rank:=Dossier.line(rank_head,"РЕЙТИНГ FACEIT",15,Dossier.MUTED,true)
	caption_rank.name="FaceitDossierWordmark"
	Dossier.natural(caption_rank)
	caption_rank.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	Dossier.natural(Dossier.line(rank_head,"EU #%d"%rank if rank>0 else "Без места",16,Dossier.ORANGE,true))
	var rating_row:=Dossier.h(elo_box,10)
	var elo:=int(profile["elo"])
	var badge:=LevelBadge.make(elo,true,48)
	badge.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	rating_row.add_child(badge)
	var elo_value:=Dossier.line(rating_row,str(elo),44,Dossier.TEXT,true)
	elo_value.name="ProfileHudElo"
	Dossier.natural(elo_value)
	var elo_unit:=Dossier.line(rating_row,"ELO",16,Dossier.MUTED,true)
	Dossier.natural(elo_unit)
	elo_unit.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var gain:=Rules.season_gain(ui.career,profile)
	var season:=Dossier.line(rating_row,"Сезон %+d"%gain,15,ProfileHUD.GREEN if gain>0 else ProfileHUD.RED if gain<0 else Dossier.MUTED,true)
	season.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	season.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	season.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	ProfileFinish.rank_meter(elo_box,elo,true)
	elo_box.get_node("ProfileHudRankProgress").add_theme_font_size_override("font_size",15)
	elo_box.get_node("ProfileHudRankMeter").custom_minimum_size.y=7
	var reflow:=func():
		var compact:=Dossier.readable_width(banner)<900
		banner.vertical=banner.size.x<(1450 if compact else 1090)
		rating.custom_minimum_size.x=530 if compact else 356
	banner.resized.connect(reflow)
	var buttons:=HFlowContainer.new()
	buttons.name="ProfileHudPrimaryActions"
	buttons.add_theme_constant_override("h_separation",6)
	buttons.add_theme_constant_override("v_separation",6)
	card.add_child(buttons)
	if str(profile["id"])=="you" and Accounts.signed_in(ui.career):
		var edit := orange_button(ui,"Аватар",Callable(ui,"_set_faceit_tab").bind("AVATARS"),false)
		edit.disabled = ui.match_busy or ui.activity_busy or ui.room_open
		buttons.add_child(edit)
	elif str(profile["id"])!="you" and Accounts.signed_in(ui.career):
		var id := str(profile["id"])
		var status := Rules.friend_status(ui.career,id)
		var friend := status == "FRIEND"
		var reason := Rules.friend_request_reason(ui.career,id)
		var label := "REMOVE FRIEND" if friend else ("CANCEL REQUEST" if status == "PENDING" else ("ACCEPT FRIEND REQUEST" if status == "INCOMING" else "SEND FRIEND REQUEST"))
		var action := Callable(ui,"_set_friend").bind(id,not friend)
		if status == "PENDING":
			action = Callable(ui,"_cancel_friend_request").bind(id)
		elif status == "INCOMING":
			action = Callable(ui,"_respond_friend_request").bind(id,true)
			reason = Rules.friend_accept_reason(ui.career,id)
		var add := orange_button(ui,ui._t(label),action,not friend and status != "PENDING")
		add.disabled = ui.match_busy or ui.activity_busy or (not friend and status != "PENDING" and not reason.is_empty())
		add.tooltip_text = ui._t(reason) if not reason.is_empty() else ui._t(Rules.impression_label(ui.career,id))
		buttons.add_child(add)
	if not club_tag.is_empty() and not club_name.is_empty():
		var team_link: Button = orange_button(ui,club_name+"  ↗",Callable(ui,"_open_club_page").bind(club_tag,0,str(profile["id"])),false)
		team_link.name = "FaceitProfileTeamLink"
		team_link.icon=Art.logo(club_tag)
		team_link.add_theme_constant_override("icon_max_width",22)
		team_link.expand_icon=true
		team_link.custom_minimum_size.x=clampf(team_link.get_theme_font("font").get_string_size(team_link.text,HORIZONTAL_ALIGNMENT_LEFT,-1,team_link.get_theme_font_size("font_size")).x+38.0,124.0,260.0)
		var refresh_team_link:=func():
			var blocked:=LinkRequest.busy_reason(ui,true)
			if not ClubBadge.known(club_tag): blocked="Этого клуба нет в текущем рейтинге."
			team_link.disabled=not blocked.is_empty()
			team_link.tooltip_text=blocked if team_link.disabled else "Открыть страницу команды: "+club_name
		team_link.mouse_entered.connect(refresh_team_link)
		team_link.focus_entered.connect(refresh_team_link)
		refresh_team_link.call()
		buttons.add_child(team_link)
	for control in buttons.get_children():
		if control is Button: ProfileHUD.button(ui,control,control.name!="FaceitProfileTeamLink" and str(profile["id"])!="you")
	var link:=LinkRequest.new()
	link.name="FaceitProfileLink"
	link.configure(ui,profile,true,ui.career.get("faceit_social",{}),linked)
	link.icon=Art.nav_icon("LINK",false)
	link.add_theme_constant_override("icon_max_width",17)
	link.expand_icon=true
	link.custom_minimum_size=Vector2(145,30)
	buttons.add_child(link)
	ProfileHUD.button(ui,link,false)
	var accent:=Color("#c1abff")
	for state in ["normal","hover","pressed"]:
		var ink:=accent if state=="hover" else accent.darkened(0.55)
		link.add_theme_stylebox_override(state,ui._make_style(Color("#27213a") if state!="pressed" else Color("#382e54"),ink,6))
	link.add_theme_stylebox_override("disabled",ui._make_style(Color("#142131"),Color("#374455"),6))
	link.add_theme_color_override("font_color",accent)
	link.add_theme_color_override("font_disabled_color",Color("#aab7ca"))

static func _room_extras(ui,box: Control,p: Dictionary) -> void:
	var id := str(p.get("id",""))
	var visible: bool=load("res://scripts/link_faceit_connections.gd").person_fields_visible(ui.career,p)
	if visible: ui._add_prospect_badge(box,preload("res://scripts/player_attributes.gd").prospect_kind(p))
	# Private psychology is not a public account flag. Use the actual
	# account's recent loss streak as an observable warning instead.
	var losses := int(p.get("recent_loss_streak",World.recent_loss_streak(p)))
	if losses>=3:
		var tilt := line(ui,box,"ВОЗМОЖЕН ТИЛЬТ",11,ORANGE,true)
		tilt.name="TiltBadge"
		tilt.tooltip_text="Три недавних поражения: возможный тильт, не подтверждённое состояние."

static func room_overview(ui, lobby: Dictionary, live: bool, parent: Control = null, with_sidebar: bool = false) -> VBoxContainer:
	var root := Matchroom.column(ui.page_container if parent==null else parent)
	root.name="FaceitRoomOverview"
	var wide := UISizes.workspace_size(ui).x>=1000
	var cols := Matchroom.room_columns(root) if with_sidebar else Matchroom.layout(root,wide)
	if not with_sidebar:
		cols[0].get_parent().add_theme_constant_override("separation",12 if wide else 8)
	for index in [0,2]:
		cols[index].add_theme_constant_override("separation",4)
	cols[0].name="FaceitTeam0"
	cols[2].name="FaceitTeam1"
	# Settlement rolls the account history forward. Keep only the pre-match
	# sample for this room, never persist the entries in the career or lobby.
	var forms: Dictionary={} if live else ui.get_meta("faceit_room_forms",{})
	if live: ui.set_meta("faceit_room_forms",forms)
	var party_board:=Matchroom.MatchParties.roster_board(lobby)
	var parties:=Matchroom.MatchParties.index(lobby,party_board,ui.ui_language=="ru")
	for side in range(2):
		if not live or with_sidebar:
			var a:=int(ui.room_result.get("our_score",-1))
			var b:=int(ui.room_result.get("enemy_score",-1))
			var result_row:=Matchroom.horizontal(cols[side*2],6)
			var team_label:=Matchroom.label(result_row,"ВАША КОМАНДА" if side==0 else "СОПЕРНИКИ",12,Matchroom.MUTED)
			team_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			Matchroom.label(result_row,"Последние 20 матчей",12,Matchroom.MUTED)
			if not live:
				Matchroom.ResultBadge.make(result_row,a if side==0 else b,b if side==0 else a,ui.ui_language=="ru")
		var roster: Array=lobby.get("ours" if side==0 else "theirs",[])
		var captain: Dictionary=Matchroom.highest_elo_player(roster)
		var captain_key := str(captain.get("id",captain.get("name","")))
		for p in roster:
			if not p is Dictionary: continue
			var player: Dictionary=p.duplicate(false)
			var player_key := str(p.get("id",p.get("name","")))
			var profile:=World.profile(ui.career,player_key)
			var form_key:="%s/%s/%s"%[player_key,p.get("account_id",""),p.get("matches",-1)]
			if live: forms[form_key]=Matchroom.FormStrip.window(profile,p)
			var rows: Array=forms.get(form_key,[])
			if not live:
				if not Matchroom.FormStrip.matches_snapshot(rows,profile,p):
					rows=Matchroom.FormStrip.window(profile,p)
			player["recent_rows"]=rows
			player["show_tally"]=with_sidebar
			player["captain"]=not captain_key.is_empty() and player_key==captain_key
			player["match_party_info"]=parties.get(str(p["id"]),{})
			player["club_at_match"]=ClubBadge.recorded(p,lobby)
			Matchroom.compact_player(ui,cols[side*2],player,p.get("stats",{}),Callable(ui,"_open_profile").bind(str(p["id"])),func(box,payload): _room_extras(ui,box,payload),side)
	var middle: VBoxContainer=cols[1]
	if with_sidebar:
		middle.name="MatchroomSidebar"
		middle.add_theme_constant_override("separation",5)
	Matchroom.map_panel(ui,middle,str(lobby.get("map","MIRAGE")),lobby.get("map_votes",{}))
	Matchroom.label(middle,"EU CENTRAL  ·  ELO %+d / %+d"%[int(lobby.get("gain",0)),int(lobby.get("loss",0))],12,Matchroom.MUTED)
	if not live:
		Matchroom.action(middle,"СМОТРЕТЬ РАУНДЫ",Callable(ui,"_select_page_section").bind("EVENTS"))
		Matchroom.action(middle,"В МАТЧМЕЙКИНГ",Callable(ui,"_close_room"),true)
		Matchroom.action(middle,"ЖАЛОБА НА ИГРОКА",Callable(ui,"_select_page_section").bind("SOCIAL"))
	elif not ui.role_selecting:
		Matchroom.action(middle,"ТАБЛИЦА МАТЧА",Callable(ui,"_select_page_section").bind("BOARD"),true)
		Matchroom.label(middle,"Матч завершится автоматически.",12,Matchroom.MUTED)
	# Player actions remain available through pages inside their own panel.
	var contacts_frame:=Matchroom.column(middle)
	contacts_frame.hide()
	ui._add_match_friend_notice(contacts_frame)
	var contacts:=UISizes.bounded_list(contacts_frame,136,"MatchroomContacts")
	var toggle := Matchroom.action(middle,"ДЕЙСТВИЯ С ИГРОКАМИ",func(): contacts_frame.visible=not contacts_frame.visible)
	toggle.name="MatchroomPlayerActions"
	middle.move_child(toggle,contacts_frame.get_index())
	for p in lobby.get("ours",[])+lobby.get("theirs",[]):
		if str(p.get("id",""))=="you": continue
		var contact: Button=ui._nickname_button(str(p.get("id","")),str(p.get("name","")),12,Color("#e8edf4"))
		contacts.add_child(contact)
		ClubBadge.attach_recorded(ui,contact,p,lobby)
		ui._add_match_friend_action(contacts,str(p.get("id","")))
	var frozen_party: Dictionary=parties.get("you",{})
	if int(frozen_party.get("number",0))>0:
		var party := Matchroom.panel(middle)
		Matchroom.label(party,Matchroom.MatchParties.short_label(frozen_party,ui.ui_language=="ru"),13)
		for person in party_board:
			var id:=str(person["id"])
			if id!="you" and int(parties.get(id,{}).get("number",-1))==int(frozen_party["number"]):
				var member: Button=ui._nickname_button(id,str(person["name"]),12,Matchroom.MUTED)
				party.add_child(member)
				ClubBadge.attach_recorded(ui,member,person,lobby)
	return middle

# Dedicated platform chrome. The career shell remains alive but hidden.
static func _clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

static func _client_brand(parent: Control, expand: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",14)
	row.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	if expand: row.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(row)
	var mark := Control.new()
	mark.custom_minimum_size=Vector2(39,30)
	mark.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	row.add_child(mark)
	mark.draw.connect(func():
		mark.draw_colored_polygon(PackedVector2Array([Vector2(0,13),Vector2(25,13),Vector2(39,0),Vector2(39,30)]),ORANGE)
	)
	for text in ["FACEIT","CS2"]:
		if text=="CS2": row.add_child(VSeparator.new())
		var label:=Label.new()
		label.text=text
		label.add_theme_font_override("font",SiteArt.BOLD)
		label.add_theme_font_size_override("font_size",27 if text=="FACEIT" else 21)
		label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		row.add_child(label)

static func chrome(ui, sidebar: ScrollContainer, top: HBoxContainer) -> void:
	var c: Dictionary = ui.career
	var busy: bool = ui.match_busy or ui.activity_busy or ui.planner_running
	var logged_in: bool = Accounts.signed_in(c) and not ui.faceit_login_required
	var account_text := Accounts.nickname(c) if logged_in else "ВОЙТИ"
	var account_icon := Art.account_avatar(c,"you")
	var history: bool=ui.faceit_workspace and ui.active_page=="FACEIT" and ui.faceit_tab=="MATCHES" and not ui.has_meta("faceit_archive_view") and logged_in
	var leaderboard:bool=ui.faceit_workspace and logged_in and ui.active_page in ["FACEIT_SEASON","LADDER","FACEIT_MONTHLY"]
	var play:bool=logged_in and ui.active_page=="FACEIT" and ui.faceit_tab=="PLAY" and not ui.room_open
	var reports:bool=logged_in and ui.active_page=="FACEIT" and ui.faceit_tab=="REPORTS" and ui.page_container.has_node("AntiCheatJournal")
	var exact:bool=history or leaderboard
	var design: Script=load("res://scripts/stats_ui/history_b.gd") if exact else null
	top.add_theme_constant_override("separation",22 if reports else (18 if leaderboard or play else 8))
	# Preserve existing controls, focus and search input when a data refresh
	# leaves the surrounding FACEIT navigation unchanged.
	var signature: Array = [ui.active_page,ui.faceit_tab,ui.ui_language,busy,logged_in,ui.room_open,ui.ladder_search if ui.active_page=="LADDER" else "",account_text,account_icon,int(c.get("elo",650)) if logged_in else 0,sidebar.get_instance_id()]
	if reports: signature.append(ui.page_container.get_node("AntiCheatJournal").get_instance_id())
	var top_count := 5 if reports or play else (4 if history else (3 if logged_in else 2))
	if top.get_meta("nr_chrome_signature",[])==signature and sidebar.get_child_count()==(1 if logged_in else 0) and top.get_child_count()==top_count:
		return
	if not logged_in: _clear(sidebar)
	_clear(top)
	top.set_meta("nr_chrome_signature",signature)
	if not logged_in:
		# These controls live outside stabilize_layout(page_container).
		# Explicit widths prevent zero-width buttons and one-letter wrapping.
		_client_brand(top,true)
		var back:=orange_button(ui,"← В КАРЬЕРУ",Callable(ui,"_exit_faceit_workspace"),false)
		back.name="ExitFaceit"
		back.disabled=busy
		back.custom_minimum_size.x=155
		back.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		back.clip_text=false
		top.add_child(back)
		return
	_sidebar(ui,sidebar,busy,play)

	if reports:
		preload("res://scripts/faceit_ui/report_style.gd").topbar(ui,top,busy)
		return
	if history: design.top_brand(top)
	if play: _client_brand(top,false)
	var search := LineEdit.new()
	search.name = "FaceitSearch"
	search.clear_button_enabled=true
	search.placeholder_text = "Поиск в FACEIT · Enter"
	if ui.active_page == "LADDER":
		search.text = ui.ladder_search
	search.custom_minimum_size.x = 180
	search.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.editable = not busy and logged_in
	search.text_submitted.connect(_submit_search.bind(ui,search))
	if play:
		search.placeholder_text="Поиск в FACEIT"
		search.custom_minimum_size.x=420
		search.size_flags_horizontal=Control.SIZE_FILL
		top.add_child(search)
		var gap := Control.new()
		gap.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		top.add_child(gap)
	elif exact: design.search_box(top,search,42 if leaderboard else 34)
	else: top.add_child(search)
	var account := orange_button(ui,account_text,Callable(ui,"_set_faceit_tab").bind("ACCOUNTS"),false)
	account.name = "FaceitTopAccount"
	account.icon = account_icon
	account.add_theme_constant_override("icon_max_width",26)
	account.custom_minimum_size.x = 130
	account.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	account.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	account.disabled = busy or ui.room_open
	if exact:
		design.field(account)
		account.custom_minimum_size=Vector2(180,46) if leaderboard else Vector2(242,34)
		account.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		account.alignment=HORIZONTAL_ALIGNMENT_LEFT
		account.add_theme_font_override("font",design.BOLD)
		account.add_theme_constant_override("icon_max_width",27)
	top.add_child(account)
	UISizes.TextReadability.fit_caption(account)
	if history: design.top_elo(top,int(c["elo"]))
	elif leaderboard:
		var elo_label:Label=design.label("%d ELO"%int(c["elo"]),18,Color("#ff5900"),true,HORIZONTAL_ALIGNMENT_RIGHT)
		elo_label.name="FaceitTopElo"
		elo_label.custom_minimum_size.x=100
		elo_label.clip_text=false
		elo_label.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		top.add_child(elo_label)
	elif logged_in:
		var elo_label := line(ui,top,"%d ELO" % int(c["elo"]),13,ORANGE,true)
		elo_label.name = "FaceitTopElo"
		elo_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		elo_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		elo_label.custom_minimum_size.x = 76

# Only the selected buttons and the play-page wordmark change between tabs.
# Rebuild for a different language or interaction lock so hints stay current.
static func _sidebar(ui,sidebar: ScrollContainer,busy: bool,play: bool) -> void:
	var active:=str(ui.faceit_tab if ui.active_page=="FACEIT" else ui.active_page)
	var signature: Array=[ui.ui_language,busy]
	if sidebar.get_child_count()==1:
		var state: Dictionary=sidebar.get_child(0).get_meta("faceit_nav",{})
		if state.get("signature")==signature:
			if state.active!=active:
				if state.buttons.has(state.active): _highlight_nav(state.buttons[state.active],false)
				if state.buttons.has(active): _highlight_nav(state.buttons[active],true)
				state.active=active
			state.brand.visible=not play
			state.region.visible=not play
			return
	_clear(sidebar)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for edge in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+edge,8)
	sidebar.add_child(margin)
	var nav := VBoxContainer.new()
	nav.add_theme_constant_override("separation",5)
	margin.add_child(nav)
	var wordmark := line(ui,nav,"FACEIT",36,WHITE,true)
	SiteArt.heading(wordmark,ORANGE)
	wordmark.add_theme_font_override("font",SiteArt.DISPLAY)
	var region:=line(ui,nav,"CS2  ·  EU CENTRAL",11,MUTED,true)
	wordmark.visible=not play
	region.visible=not play
	var buttons: Dictionary={}
	margin.set_meta("faceit_nav",{"signature":signature,"active":active,"buttons":buttons,"brand":wordmark,"region":region})

	var items := [
		["PLAY","Играть",Callable(ui,"_faceit_open_play")],
		["PROFILE","Профиль",Callable(ui,"_faceit_profile")],
		["LADDER","Рейтинг",Callable(ui,"_show_page").bind("LADDER")],
		["FACEIT_MONTHLY","Ладдер месяца",Callable(ui,"_show_page").bind("FACEIT_MONTHLY")],
		["STATS","Статистика",Callable(ui,"_show_page").bind("STATS")],
		["MATCHES","История матчей",Callable(ui,"_set_faceit_tab").bind("MATCHES")],
		["SOCIAL","Друзья",Callable(ui,"_show_page").bind("SOCIAL")],
		["LFG","Поиск пати",Callable(ui,"_open_faceit_social").bind("LFG")],
		["LIVE","LIVE · Матчи",Callable(ui,"_open_live_list")],
		["FACEIT_SEASON","Сезон",Callable(ui,"_show_page").bind("FACEIT_SEASON")],
		["REPORTS","Жалобы",Callable(ui,"_set_faceit_tab").bind("REPORTS")]
	]
	for item in items:
		var key := str(item[0])
		if key in ["LADDER","SOCIAL","FACEIT_SEASON"]:
			nav.add_child(HSeparator.new())
		var button := orange_button(ui,str(item[1]),item[2],false)
		button.name = "FaceitNav" + key
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = 41
		button.clip_text = true
		button.icon = Art.nav_icon("FACEIT" if key in ["HOME","PLAY"] else ("PROFILE" if key in ["ACCOUNTS","AVATARS"] else ("SOCIAL" if key in ["REPORTS","LFG"] else "CALENDAR" if key=="MATCHES" else key)),false)
		button.add_theme_constant_override("icon_max_width",18)
		button.add_theme_constant_override("h_separation",10)
		if button.has_theme_font_override("font"): button.set_meta("nav_idle_font",button.get_theme_font("font"))
		buttons[key]=button
		_highlight_nav(button,key==active)
		button.disabled = busy
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		SharedSkin.set_button_hint(button,ui._t("Finish the current activity first.") if busy else ui._t("Sign in to FACEIT first."))
		nav.add_child(button)
	var exit_button := orange_button(ui,"← В КАРЬЕРУ",Callable(ui,"_exit_faceit_workspace"),false)
	exit_button.name = "ExitFaceit"
	exit_button.disabled = busy
	SharedSkin.set_button_hint(exit_button,ui._t("Finish the current activity first."))
	nav.add_child(exit_button)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nav.add_child(spacer)
	nav.add_child(GameBrand.view(Vector2(0,54),false,"FaceitCareerBrand"))

static func _highlight_nav(button: Button,selected: bool) -> void:
	button.begin_bulk_theme_override()
	button.add_theme_color_override("icon_normal_color",ORANGE if selected else WHITE)
	if selected:
		button.add_theme_font_override("font",UISizes.TextReadability.BOLD)
	elif button.has_meta("nav_idle_font"):
		button.add_theme_font_override("font",button.get_meta("nav_idle_font"))
	else:
		button.remove_theme_font_override("font")
	var nav_style := _native_surface(Color("#38251f") if selected else Color.TRANSPARENT,Color.TRANSPARENT)
	nav_style.set_border_width_all(0)
	nav_style.content_margin_left=8
	if selected:
		nav_style.border_width_left=4
		nav_style.border_color=ORANGE
	button.add_theme_stylebox_override("normal",nav_style)
	var highlighted := nav_style.duplicate() as StyleBoxFlat
	highlighted.bg_color=Color("#492c1f") if selected else Color("#242831")
	button.add_theme_stylebox_override("hover",highlighted)
	button.add_theme_color_override("font_color",Color("#ff9a61") if selected else Color("#dae0ea"))
	button.end_bulk_theme_override()

static func _submit_search(_value: String, ui, entry: LineEdit) -> void:
	ui._faceit_search_player(entry)

static func _flow(parent: Control) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation",9)
	flow.add_theme_constant_override("v_separation",9)
	parent.add_child(flow)
	return flow

static func _column(parent: Control, minimum: float, ratio: float = 1.0) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = minimum
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_stretch_ratio = ratio
	column.add_theme_constant_override("separation",9)
	parent.add_child(column)
	return column

static func _metric_row(ui, parent: Control, profile: Dictionary, stats: Dictionary) -> void:
	var row := _flow(parent)
	var rated := int(stats["count"])>0
	for item in [["Rating","%.2f" % float(stats["rating"]) if float(stats["rating"])>=0 else "—"],["K/D","%.2f" % float(stats["kd"]) if rated else "—"],["ADR","%.1f" % float(stats["adr"]) if float(stats["adr"])>=0 else "—"],["HS%","%.0f%%" % float(stats["hs"]) if rated else "—"],["Победы, %","%.0f%%" % float(stats["winrate"]) if rated else "—"]]:
		var frame := PanelContainer.new()
		frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		frame.custom_minimum_size.x=54
		var skin: StyleBoxFlat=ui._make_style(Color("#16273b"),Color("#34506d"),7)
		skin.border_width_top=2
		frame.add_theme_stylebox_override("panel",skin)
		row.add_child(frame)
		var tile := _column(frame,48)
		tile.add_theme_constant_override("separation",2)
		var caption := line(ui,tile,str(item[0]),10,MUTED)
		caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var number := line(ui,tile,str(item[1]),19,ORANGE if str(item[0])=="Rating" else WHITE,true)
		number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

static func _trend(ui, parent: Control, profile: Dictionary) -> void:
	var samples: Array = []
	var entries: Array = profile.get("history",[])
	for item in entries.slice(maxi(0,entries.size()-20)):
		if item is Dictionary and (item.get("rating") is float or item.get("rating") is int) and float(item["rating"])>=0:
			samples.append(float(item["rating"]))
	var chart := Charts.new()
	chart.configure("TREND",samples,PackedStringArray(["НЕТ ДАННЫХ МАТЧЕЙ","ПОСЛЕДНИЕ 20 МАТЧЕЙ"]))
	parent.add_child(chart)

static func _results(ui, parent: Control, profile: Dictionary) -> void:
	var results := HBoxContainer.new()
	parent.add_child(results)
	var history: Array = profile.get("history",[])
	if history.is_empty():
		line(ui,results,"Матчей пока нет",12,MUTED)
	for item in history.slice(maxi(0,history.size()-5)):
		var won := bool(item.get("won",false))
		var chip := PanelContainer.new()
		chip.custom_minimum_size = Vector2(28,27)
		chip.add_theme_stylebox_override("panel",ui._make_style(Color("#173623") if won else Color("#401c20"),Color("#24482d") if won else Color("#642b31"),4))
		results.add_child(chip)
		var text := line(ui,chip,"W" if won else "L",13,Color("#61d66c") if won else Color("#f27479"),true)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

static func _friends(ui, parent: Control) -> void:
	var c: Dictionary = ui.career
	var social := Rules.social(c)
	var card := panel(ui,parent,"ДРУЗЬЯ"+" · "+str(social["friends"].size()))
	var count := 0
	var live := World.live_ids(c)
	for id in social["friends"]:
		if count>=5:
			break
		var player := World.profile(c,str(id))
		if player.is_empty():
			continue
		var row := HBoxContainer.new()
		card.add_child(row)
		row.add_child(Art.view(Art.account_avatar(c,str(id)),Vector2(UISizes.LIST_AVATAR,UISizes.LIST_AVATAR)))
		var info := _column(row,85)
		var show_person: bool=load("res://scripts/link_faceit_connections.gd").person_fields_visible(c,player)
		var caption := AgeUI.append_caption(str(player["name"]),player,int(c.get("day",1)),ui.ui_language) if show_person else str(player["name"])
		var friend_name := line(ui,info,caption,13,WHITE,true)
		ClubBadge.attach_current(ui,friend_name,str(id))
		if show_person: friend_name.tooltip_text=AgeUI.hint(player,int(c.get("day",1)),ui.ui_language)
		var status := Rules.public_presence(c,str(id),Rules.presence(c,str(id),ui.party_ids,live))
		var detail := Rules.public_presence_detail(c,str(id),status)
		var tint := Color("#61d66c") if status in ["ONLINE","PARTY","QUEUED FOR FACEIT"] else (Color("#ffb35a") if status in ["IN TOURNAMENT","PREPARING FOR TOURNAMENT","TEAM MATCH DAY","IN MATCH","TEAM PRACTICE","STREAMING"] else MUTED)
		line(ui,info,ui._t(status)+(" · "+detail if not detail.is_empty() else ""),11,tint)
		var action := orange_button(ui,"›",Callable(ui,"_open_profile").bind(str(id)),false)
		action.disabled = ui.match_busy or ui.activity_busy
		row.add_child(action)
		count += 1
	if count==0:
		line(ui,card,"Найди игроков в рейтинге или после матча.",12,MUTED)
	var all_friends := orange_button(ui,"ВСЕ ДРУЗЬЯ",Callable(ui,"_show_page").bind("SOCIAL"),false)
	all_friends.disabled = ui.match_busy or ui.activity_busy
	card.add_child(all_friends)
	var pending_in := 0
	var pending_out := 0
	for request in social["friend_requests"].values():
		pending_in += int(request.get("status","")=="INCOMING")
		pending_out += int(request.get("status","")=="PENDING")
	for item in [["INCOMING",pending_in,"INCOMING REQUESTS"],["OUTGOING",pending_out,"OUTGOING REQUESTS"]]:
		var request_button := orange_button(ui,ui._t(str(item[2]))+" · "+str(item[1]),Callable(ui,"_set_social_tab").bind(str(item[0])),false)
		request_button.disabled = ui.match_busy or ui.activity_busy
		card.add_child(request_button)
