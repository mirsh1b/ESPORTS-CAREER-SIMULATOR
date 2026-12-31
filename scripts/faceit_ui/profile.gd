extends "res://scripts/faceit_ui/kit.gd"

const Connections = preload("res://scripts/faceit_ui/connections.gd")
const Friendships = preload("res://scripts/faceit_ui/friendships.gd")
const Lobby = preload("res://scripts/faceit_ui/lobby.gd")
const ModerationModule = preload("res://scripts/faceit_ui/moderation.gd")
const Rivals = preload("res://scripts/faceit_ui/rivals.gd")
const RolesModule = preload("res://scripts/faceit_ui/roles.gd")

const FirstProfile = preload("res://scripts/faceit_ui/first_profile.gd")
const Dossier=preload("res://scripts/faceit_profile_dossier.gd")

static func profile(ui) -> void:
	# The old career-person dossier is no longer a navigable screen.
	if not ui.faceit_workspace:
		ui._open_profile(ui.profile_id)
		return
	var id: String = ui.profile_id
	var p := World.profile(ui.career, id)
	if p.is_empty():
		ProfileLayout.tab_bar(ui)
		ui.page_container.add_child(ui._label("Игрок не найден.",16,RED,true))
		return
	# Resolve account ownership once for this synchronous render, after any
	# legacy account repair. Nothing here is shared with a later click or tick;
	# the LINK button still validates again when the player actually clicks it.
	Accounts.state(ui.career)
	var row_context := ClubBadge.ui_context(ui.career)
	var verification: Dictionary = row_context["verification"]
	# A private FACEIT account must not act as a shortcut to the person dossier.
	var alias_account := bool(p.get("is_alias",false)) or id.begins_with("npc_alt_")
	var person_visible: bool=id=="you" or (not alias_account and (not ui.faceit_workspace or LinkSections.faceit_connection(ui.career,p,verification)))
	if alias_account and not ui.faceit_workspace:
		# Even an old general-profile route cannot turn an alias into a person.
		ui.faceit_workspace=true
	if not person_visible and str(ui.profile_tab) not in ["FACEIT","SOCIAL"]:
		ui.profile_tab="FACEIT"
		ui.set_meta("ProfileFACEITView",0)
	# Old history and legacy callers can still carry retired universal tabs.
	if str(ui.profile_tab) not in ["FACEIT","SOCIAL","MODES","CAREER","CHEMISTRY"]:
		ui.profile_tab="FACEIT"
		ui.set_meta("ProfileFACEITView",0)
	# Normalize old persisted/caller-selected social routes before drawing any tabs.
	if ui.faceit_workspace and str(ui.profile_tab)=="SOCIAL":
		ui.profile_tab="FACEIT"
		ui.set_meta("ProfileFACEITView",3 if ui.room_open else (5 if id!="you" else 4))
	# The passport is shared by every permitted route. The pages themselves
	# still own data access and keep their original interaction/focus paths.
	var recent := World.stats(p)
	# Reuse this render's account views, not a persistent/cross-career cache.
	var show_compare: bool = ui.faceit_workspace and str(ui.profile_tab)=="FACEIT" and not p.has("retired_day")
	var page_ladder: Array = World.account_ladder(ui.career) if show_compare else []
	var rank := World.account_rank_in(page_ladder,id,int(p["elo"])) if show_compare else World.account_rank(ui.career,id)
	# One official archive selection per profile build. All overview and
	# history panels read the same snapshot, including an empty selection.
	var recorded_maps: Array=[] if ui.faceit_workspace else ProfileLayout.official_maps(ui,p)
	var development := Attributes.ensure(p)
	var unified_faceit: bool = ui.faceit_workspace and str(ui.profile_tab)=="FACEIT"
	var compact_history: bool = id!="you" and not bool(p.get("is_alias",false)) and (ui.profile_tab=="CAREER" or (p.has("retired_day") and ui.profile_tab!="SOCIAL" and not unified_faceit))
	var first: bool=unified_faceit and id=="you" and p.get("history",[]).is_empty()
	var dossier: Dictionary={}
	var work: VBoxContainer
	var heading: Label
	var follower_id := Rules.Followers.key(ui.career,id)
	if first:
		work=FirstProfile.mount(ui,p,rank)
		ProfileLayout.tab_bar(ui,verification)
	else:
		dossier=Dossier.mount(ui,p)
		work=dossier.work
		var rail: VBoxContainer=dossier.rail
		heading=dossier.title
		heading.text=Dossier.title_for(str(ui.profile_tab)) if ui.profile_tab!="FACEIT" else "Обзор результатов"
		if ui.faceit_workspace:
			var club_tag := ProfileLayout.club_tag(ui.career,p) if person_visible else ""
			Portal.profile_banner(ui,p,rank,club_tag,ProfileLayout.club_name(club_tag) if not club_tag.is_empty() else "",verification,rail)

		else:
			if Accounts.signed_in(ui.career):
				var controls: Container = HBoxContainer.new() if ui.page_scroll.size.x>=820.0 else HFlowContainer.new()
				controls.add_theme_constant_override("separation",8)
				ui.page_container.add_child(controls)
				if id == "you":
					var avatar_button: Button = ui._button("СМЕНИТЬ АВАТАР",Callable(ui,"_set_faceit_tab").bind("AVATARS"),false)
					avatar_button.disabled = ui.match_busy or ui.activity_busy or ui.room_open
					RuntimeUI.fit_flow_button(avatar_button)
					controls.add_child(avatar_button)
				else:
					Friendships.friendship_controls(ui,controls,id)
					if controls is HBoxContainer:
						for child in controls.get_children():
							if child is Label: child.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var medical := Injuries.describe(p,int(ui.career.get("day",1)),ui.ui_language=="ru")
		if person_visible and not medical.is_empty():
			var injury_label: Label = ui._label(medical,14,RED,true)
			injury_label.name = "ProfileInjuryStatus"
			injury_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rail.add_child(injury_label)
		var compact_row := HFlowContainer.new()
		compact_row.name = "ChronicleSocialHeader" if compact_history else "ProfileSocialHeader"
		compact_row.add_theme_constant_override("h_separation",8)
		compact_row.add_theme_constant_override("v_separation",4)
		var social_slot := ui.page_container.find_child("ProfileHudSocialSlot",true,false) as Control if ui.faceit_workspace else null
		if social_slot!=null: social_slot.add_child(compact_row)
		else: ui.page_container.add_child(compact_row)
		var social_header: Control = compact_row
		if id!="you":
			var status := Rules.public_presence(ui.career,id,Rules.presence(ui.career,id,ui.party_ids))
			social_header.add_child(ui._label(presence_text(ui,id,status),13,presence_color(status),true))
			ProfileLiveMatch.add_button(ui,social_header,id)
			if Accounts.signed_in(ui.career):
				var message_button: Button = ui._button("НАПИСАТЬ",Callable(ui,"_open_social_contact").bind(id),true)
				message_button.name = "ProfileMessage"
				message_button.disabled = ui.match_busy or ui.activity_busy or not Rules.can_message(ui.career,id)
				social_header.add_child(message_button)
		var follower_row: Control = social_header
		var follower_label: Button = ui._button("Подписчики · %d ›"%Rules.Followers.count(ui.career,follower_id),Connections._open_connections.bind(ui,id,"FOLLOWERS"),false)
		follower_label.name = "ProfileFollowers"
		follower_row.add_child(follower_label)
		var friend_list: Button=ui._button("Друзья · %d ›"%Connections._profile_friend_ids(ui,id).size(),Connections._open_connections.bind(ui,id,"FRIENDS"),false)
		friend_list.name="ProfileFriends"
		follower_row.add_child(friend_list)
		if id!="you" and Accounts.signed_in(ui.career):
			var following := Rules.Followers.follows(ui.career,follower_id,Rules.Followers.key(ui.career,"you"))
			var follow: Button = ui._button("ОТПИСАТЬСЯ" if following else "ПОДПИСАТЬСЯ",Callable(ui,"_set_follow").bind(id,not following),not following)
			follow.name = "ProfileFollowButton"
			follow.disabled = ui.match_busy or ui.activity_busy
			follower_row.add_child(follow)
		ProfileLayout.tab_bar(ui,verification)
		var inventory_button: Button = ui._button("Инвентарь",func(): SkinUI.open_profile(ui,p),false)
		inventory_button.name = "ProfileInventory"
		inventory_button.disabled = ui.match_busy or ui.activity_busy or ui.room_open or ui.planner_running
		var primary_actions:=rail.find_child("ProfileHudPrimaryActions",true,false) as Control
		if primary_actions!=null:
			primary_actions.add_child(inventory_button)
			ProfileHUD.button(ui,inventory_button)
		else: follower_row.add_child(inventory_button)
		for control in social_header.get_children():
			control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			if control is Button:
				control.custom_minimum_size.y = 30
				if control.name=="ProfileWatchLive":
					ProfileHUD.button(ui,control,true)
					ProfileLiveMatch.fit_caption(control)
				elif social_slot!=null: ProfileHUD.button(ui,control)
		if person_visible:
			var role_key:=str(ui.career.get("preferred_role","")) if id=="you" else str(p.get("preferred_role",""))
			if not role_key.is_empty():
				var role_panel:=Dossier.v(rail,5)
				Dossier.line(role_panel,"ИГРОВАЯ РОЛЬ",12,Dossier.MUTED,true)
				Dossier.line(role_panel,Roles.Choice.title(role_key,true)+"  ·  "+role_key,16,Dossier.TEXT,true)
				if id=="you":
					var role_change: Button=ui._button("Сменить роль",Callable(ui,"_open_role_choice").bind(false),false)
					role_change.name="CharacterChangeRole"
					role_change.disabled=ui.match_busy or ui.activity_busy or ui.planner_running
					role_change.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
					ProfileHUD.button(ui,role_change)
					Dossier.action_width(role_change,148)
					role_panel.add_child(role_change)
		Dossier.safety(ui,rail,id)
	ui.top_title.text = ProfileLayout.localized_text(ui,"PLAYER PROFILE","ПРОФИЛЬ ИГРОКА") + " · " + str(p["name"])
	if ui.profile_tab=="CHEMISTRY":
		ChemistryUI.build(ui,work,p)
		return
	if ui.profile_tab=="MODES":
		ModeStatsUI.build(ui,work,p)
		return
	var profile_content: Control = work
	var overview: Control=profile_content
	var about: Control=profile_content
	var about_tail: Control=profile_content
	var about_secondary: Control=profile_content
	var account_second: Control=profile_content
	var training_second: Control=profile_content
	var analysis: Control=profile_content
	var extra: Control=profile_content
	var training: Control=profile_content
	var metrics: Control=profile_content
	var maps: Control=profile_content
	var relations: Control=null
	var training_index := -1
	if compact_history:
		if str(ui.profile_tab)=="CAREER":
			var career_columns:=HFlowContainer.new()
			career_columns.add_theme_constant_override("h_separation",10)
			career_columns.add_theme_constant_override("v_separation",8)
			work.add_child(career_columns)
			var chronicle:=VBoxContainer.new()
			chronicle.custom_minimum_size.x=560
			chronicle.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			chronicle.size_flags_stretch_ratio=3.0
			career_columns.add_child(chronicle)
			var report:=ChronicleUI.build(ui,chronicle,p)
			var contract:=VBoxContainer.new()
			contract.custom_minimum_size.x=220
			contract.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			career_columns.add_child(contract)
			ProfileLayout.career(ui,contract,p)
			ChronicleUI.highlights(ui,contract,report)
		else: ChronicleUI.build(ui,work,p)
		profile_content=ChronicleUI.details(ui,work)
		# Keep details reachable on a short screen; the full content still unfolds below.
		if str(ui.profile_tab)=="CAREER":
			var toggle:=ui.page_container.find_child("ChronicleDetailsToggle",true,false) as Button
			var target:=ui.page_container.find_child("ProfileContractHud",true,false) as Control
			if toggle!=null and target!=null:
				var side: Node=target.get_parent().get_parent().get_parent()
				toggle.reparent(side,false)
				toggle.toggled.connect(func(open: bool):
					if open: ui.page_scroll.call_deferred("ensure_control_visible",profile_content))
		overview=profile_content
		about=profile_content
		analysis=profile_content
		extra=profile_content
		training=profile_content
	else:
		var captions: Array = ["Обзор","Информация","История и сравнение","Подробнее"] if ui.ui_language=="ru" else ["Overview","About","History & comparison","Details"]
		if not ui.faceit_workspace and str(ui.profile_tab) in ["ATTRIBUTES","FACEIT"]:
			captions[2]="ПРО-матчи" if ui.ui_language=="ru" else "Pro matches"
		if str(ui.profile_tab)=="SOCIAL":
			captions[2]="Связи и матчи" if ui.ui_language=="ru" else "Connections & matches"
			captions[3]="Аккаунт и жалобы" if ui.ui_language=="ru" else "Account & reports"
		elif unified_faceit:
			captions[2]="Матчи" if ui.ui_language=="ru" else "Matches"
			captions[3]="Аккаунт и жалобы" if ui.ui_language=="ru" else "Account & reports"
		if str(ui.profile_tab)=="ATTRIBUTES" and id=="you":
			captions.append("Тренировки" if ui.ui_language=="ru" else "Training")
		var metrics_index := -1
		var maps_index := -1
		# General character skills are a single subtab, separate from pro maps.
		if not ui.faceit_workspace and str(ui.profile_tab)=="ATTRIBUTES":
			metrics_index=captions.size()
			captions.append("Навыки" if ui.ui_language=="ru" else "Skills")
		# Map knowledge is private and is rendered only for the controlled player.
		if str(ui.profile_tab)=="ATTRIBUTES" and id=="you":
			maps_index=captions.size()
			captions.append("Карты" if ui.ui_language=="ru" else "Maps")
		var scout_index := -1
		if id!="you" and str(ui.profile_tab)=="FACEIT":
			scout_index = captions.size()
			captions.append("Навыки" if ui.ui_language=="ru" else "Skills")
		var relation_index := -1
		if unified_faceit:
			relation_index=captions.size()
			captions.append("Отношения" if ui.ui_language=="ru" else "Relationships")
		# Keep quick player development and recovery controls inside the active
		# FACEIT profile. The old ATTRIBUTES route is no longer a top-level profile.
		if unified_faceit and id=="you":
			training_index=captions.size()
			captions.append("Тренировки" if ui.ui_language=="ru" else "Training")
		var views := RuntimeUI.workspace_tabs(ui,profile_content,"Profile"+str(ui.profile_tab)+"View",captions)
		if relation_index>=0:
			relations=views[relation_index]
			relations.name="ProfileRelationships"
		if not ui.faceit_workspace: ProfileLayout.style_subtabs(views[0].get_parent() as TabContainer)
		if ui.faceit_workspace:
			ProfileHUD.tabs(ui,views[0].get_parent() as TabContainer)
			if first: FirstProfile.tabs(views[0].get_parent() as TabContainer)
			else: Dossier.bind_tabs(views[0].get_parent() as TabContainer,heading)
		if scout_index>=0: _scouted_attributes(ui,views[scout_index],p,development,id,verification,person_visible)
		overview=views[0]
		about=views[1]
		about.name="ProfileAboutList"
		about_tail=about
		about_secondary=about
		if unified_faceit:
			var about_deck:=Dossier.spread(about,"ProfileAboutCards")
			about=about_deck[0]
			about_secondary=about_deck[1]
			var facts: VBoxContainer=ui._card(about,"Об аккаунте FACEIT","",0)
			Dossier.caption_row(facts,"Игровой ник",str(p["name"]))
			Dossier.caption_row(facts,"Рейтинг",str(int(p["elo"]))+" ELO")
			var region:=str(p.get("country","")).strip_edges()
			if not region.is_empty(): Dossier.caption_row(facts,"Регион / страна",region)
			if not person_visible:
				var notice: VBoxContainer=ui._card(about,"Личность закрыта","",0)
				var note:=Dossier.line(notice,"Владелец не раскрыл личный профиль.",15,Dossier.MUTED)
				note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		# The dedicated FACEIT match tab has its own responsive pager. Do not
		# constrain that pager inside a second 280px list.
		var no_pro_maps: bool=not ui.faceit_workspace and str(ui.profile_tab)=="ATTRIBUTES" and recorded_maps.is_empty()
		analysis=views[2] if unified_faceit or no_pro_maps else RuntimeUI.bounded_list(views[2],280,"ProfileAnalysisList")
		if unified_faceit:
			var account_deck:=Dossier.spread(views[3],"ProfileDetailList")
			extra=account_deck[0]
			account_second=account_deck[1]
		else:
			extra=RuntimeUI.bounded_list(views[3],280,"ProfileDetailList")
			account_second=extra
		if training_index>=0:
			var practice_deck:=Dossier.spread(views[training_index],"ProfileTrainingList")
			training=practice_deck[0]
			training_second=practice_deck[1]
		elif str(ui.profile_tab)=="ATTRIBUTES" and id=="you":
			training=RuntimeUI.bounded_list(views[4],280,"ProfileTrainingList")
		else:
			training=extra
		metrics=views[metrics_index] if metrics_index>=0 else overview
		maps=views[maps_index] if maps_index>=0 else extra
		if str(ui.profile_tab)=="SOCIAL" and ui.room_open:
			(views[0].get_parent() as TabContainer).current_tab=3
	# Flow layout responds to the actual page width (not the whole window).
	# Two columns on desktop, stacked when the sidebar or UI scaling leaves less space.
	var hud_overview: bool=ui.faceit_workspace and str(ui.profile_tab)=="FACEIT" and not compact_history
	if first:
		FirstProfile.overview(ui,overview,p,verification)
	elif hud_overview:
		ProfileHUD.summary(ui,overview,recent)
	var columns := HFlowContainer.new()
	columns.name = "ProfileColumns"
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("h_separation",10)
	columns.add_theme_constant_override("v_separation",10)
	overview.add_child(columns)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 300
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.12
	columns.add_child(left)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 360
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.0
	if not compact_history and not ui.faceit_workspace and str(ui.profile_tab) in ["ATTRIBUTES","FACEIT","SOCIAL"]:
		(metrics if str(ui.profile_tab)!="SOCIAL" else analysis).add_child(right)
	else:
		columns.add_child(right)
	if hud_overview:
		var fit_overview:=func():
			var tight:=Dossier.readable_width(ui.page_scroll)<990
			left.custom_minimum_size.x=maxf(300.0,columns.size.x*.60) if tight else 300
			right.custom_minimum_size.x=maxf(360.0,columns.size.x*.60) if tight else 360
		columns.resized.connect(fit_overview)
		fit_overview.call_deferred()
	# A chart point, the five-match preview and the archive refer to the same
	# exact history index. Resolve each linked card and party once per render.
	var recorded_entries: Dictionary={}
	if first:
		ProfileHUD.account_status(ui,extra,p)
	elif hud_overview:
		var trend_chart:=ProfileHUD.performance(ui,left,p,recorded_entries,overview,dossier.form)
		Portal._history_list(ui,right,p,true,trend_chart,recorded_entries)
		ProfileHUD.account_status(ui,extra,p)
	elif ui.faceit_workspace:
		Portal.profile_metrics(ui,left,p,recent,rank)
	else:
		ProfileLayout.hero(ui,left,p,recent,development,rank,recorded_maps)
	if not ui.faceit_workspace and str(ui.profile_tab)=="CAREER":
		ProfileLayout.CharacterLinks.pro_card(ui,left,p,ProfileLayout.club_tag(ui.career,p),recorded_maps)
	# Above secondary reputation and activity panels; in FACEIT this is the
	# first card of the right column, so the existing match list stays intact.
	if person_visible:
		ProfileLayout.biography(ui,(right if ui.faceit_workspace else left) if compact_history else about,p)
		var respect := Respect.breakdown(ui.career,p,-1,true)
		var respect_card: VBoxContainer = ui._card(left if compact_history else about_secondary,"УВАЖЕНИЕ" if ui.ui_language=="ru" else "RESPECT","",0)
		respect_card.add_child(ui._label("%.0f / 100 · %s" % [float(respect["score"]),Respect.tier(float(respect["score"]),ui.ui_language)],19,WHITE,true))
		var respect_detail: Label = ui._label(("FACEIT %.0f · Проф. сцена %.0f · Трофеи %.0f · Награды %.0f" if ui.ui_language=="ru" else "FACEIT %.0f · Pro scene %.0f · Trophies %.0f · Awards %.0f") % [respect["faceit"],respect["professional"],respect["trophies"],respect["annual"]],12,MUTED,false)
		respect_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		respect_card.add_child(respect_detail)
		respect_card.add_child(ui._label(("Подписчики: +%.1f уважения" if ui.ui_language=="ru" else "Followers: +%.1f respect") % float(respect["followers"]),12,MUTED,false))
		respect_card.add_child(ui._label(("Скины: +%.1f уважения" if ui.ui_language=="ru" else "Skins: +%.1f respect") % float(respect.get("skins",0.0)),12,MUTED,false))
		if float(respect["legacy"])>0.0:
			respect_card.add_child(ui._label(("Наследие %.0f" if ui.ui_language=="ru" else "Legacy %.0f") % float(respect["legacy"]),13,WHITE,true))
	var followers: Dictionary = Rules.Followers.graph(ui.career).get(follower_id,{})
	if not followers.is_empty():
		var fan_card: VBoxContainer = ui._card(left if compact_history else about_secondary,"Последние подписчики" if ui.ui_language=="ru" else "Recent followers","",0)
		var fan_ids := followers.keys()
		fan_ids.sort_custom(func(a,b): return int(followers[a])>int(followers[b]))
		for raw in fan_ids.slice(0,8):
			var fan_id := str(raw)
			if fan_id.begins_with("you:"):
				# Only the active public account name may be shown here.
				if fan_id==Rules.Followers.key(ui.career,"you"):
					fan_card.add_child(ui._label(Accounts.nickname(ui.career),12,WHITE,false))
				continue
			var fan := World.profile(ui.career,fan_id)
			if not fan.is_empty():
				fan_card.add_child(ui._profile_button(fan_id,str(fan["name"]),24,120,"",true,row_context))
	if p.has("retired_day"):
		ProfileLayout.label(ui,left,"RETIRED",15,MUTED,true)
		var retirement_parent: Control=analysis if unified_faceit else right
		var retirement: VBoxContainer = ui._card(retirement_parent,"АРХИВ КАРЬЕРЫ","История завершивших карьеру игроков сохраняется.",0)
		if person_visible:
			retirement.add_child(ui._label("%s %d · %s %d" % [ui._t("RETIREMENT DAY"),int(p["retired_day"]),ui._t("AGE"),int(development["age"])],13,WHITE,true))
			retirement.add_child(ui._label("%s · %d ELO · %d %s" % [str(p.get("last_club","")),int(p["elo"]),int(p["matches"]),ui._t("MATCHES")],13,MUTED,false))
			var life: Dictionary = p.get("career_life", {})
			retirement.add_child(ui._label("%s: %d ELO · %s: %d" % [ui._t("PEAK ELO"),int(p.get("peak_elo",life.get("peak_elo",p["elo"]))),ui._t("OFFICIAL MAPS"),int(life.get("pro_maps",0))],13,WHITE,false))
		ProfileLayout.history(ui,retirement_parent,p,recorded_maps)
		# Retired players can still review authentic stored FACEIT scoreboards.
		if str(ui.profile_tab)=="FACEIT":
			_profile_matches(ui,retirement_parent,p,false,recorded_entries)
		if unified_faceit and relations!=null:
			_faceit_relationships(ui,relations,p,id,row_context)
			_faceit_account_reports(ui,extra,id)
		if not compact_history and person_visible:
			var honors: VBoxContainer = ui._card(extra if unified_faceit else profile_content,"НАГРАДЫ КАРЬЕРЫ","",0)
			AwardsUI.profile(ui,honors,id)
			FaceitSeasonUI.profile(ui,honors,id)
		return
	if id!="you" and person_visible:
		var person := Accounts.owner(ui.career,id)
		if not person.is_empty():
			var day := int(ui.career["day"])
			var activity_card: VBoxContainer = ui._card(left if compact_history else about,"АКТИВНОСТЬ FACEIT","",0)
			var group := Activity.display_category(person)
			activity_card.add_child(ui._label("%s · %s %d" % [ui._t(group),ui._t("TODAY"),Activity.count(person,day)],13,WHITE,true))
			activity_card.add_child(ui._label("%s %d" % [ui._t("THIS WEEK"),Activity.week_count(person,day)],12,MUTED,false))
			if Accounts.owner_id(id)==id:
				var today := Activity.day_type(person,day)
				if today!="NORMAL":
					activity_card.add_child(ui._label(ui._t(today),12,GREEN,true))
				var window := Activity.schedule(person,day)
				if group=="ATHLETE" and Accounts.owner_id(id)==id:
					activity_card.add_child(ui._label(ui._t(str(Activity.Athlete.config(person)["sport"]))+" · "+ui._t(Activity.Athlete.day_kind(person,day)),13,GREEN,true))
					for offset in range(7):
						var d := day+offset
						var w := Activity.schedule(person,d)
						var hours := "%02d:%02d–%02d:%02d"%[floori(float(w.x)/60.0),w.x%60,floori(float(w.y)/60.0),w.y%60] if w!=Vector2i.ZERO else "—"
						var line: Label = ui._label("%s %d · %s · %s"%[ui._t("DAY"),d,ui._t(Activity.Athlete.day_kind(person,d)),hours],12,MUTED,false)
						line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
						activity_card.add_child(line)
				else:
					activity_card.add_child(ui._label("%s %02d:%02d–%02d:%02d" % [ui._t("QUEUE WINDOW"),floori(float(window.x)/60.0),window.x%60,floori(float(window.y)/60.0),window.y%60],12,MUTED,false))
			var follow: Button = ui._button("НЕ СЛЕДИТЬ" if ui.live_world.is_following(ui.career,id) else "СЛЕДИТЬ",Callable(ui,"_toggle_live_follow").bind(id),false)
			follow.disabled = ui.match_busy or ui.activity_busy
			activity_card.add_child(follow)
	# Public statistics may indicate an anomaly, not hidden purchase truth.
	if id!="you" and World.public_rating_anomaly(p,recent):
		ProfileLayout.label(ui,left,ProfileLayout.localized_text(ui,"Unusual rating / recent results · not proof.","Необычное соотношение рейтинга и результатов · не доказательство."),12,Color("#f4bd63"),true)
	if Accounts.suspected(p,recent):
		ProfileLayout.label(ui,left,ProfileLayout.localized_text(ui,"Potential smurf · not proof.","Возможный смурф · не доказательство."),12,Color("#f4bd63"),true)
	if Moderation.banned(ui.career,id):
		var suspension: String=ui._t("FACEIT matchmaking suspended.")
		if id=="you": suspension+=" · "+BanCalendar.date_text(Moderation.ban_until(ui.career,id))
		ProfileLayout.label(ui,left,suspension,12,RED,true)
	match str(ui.profile_tab):
		"FACEIT":
			if not hud_overview:
				var cards := GridContainer.new()
				cards.columns = 3 if not ui.faceit_workspace and ui.page_scroll.size.x>=820.0 else 2
				cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				right.add_child(cards)
				ui._add_stat_card(cards,"ELO",str(int(p["elo"])),Rules.label(int(p["elo"])))
				ui._add_stat_card(cards,"ELO ЗА СЕЗОН","%+d" % Rules.season_gain(ui.career,p),"Изменение рейтинга в текущем сезоне")
				ui._add_stat_card(cards,"МАТЧИ",str(int(p["matches"])),"Всего за карьеру")
				ui._add_stat_card(cards,"ДОЛЯ ПОБЕД","%.1f%%" % float(recent["winrate"]) if int(recent["count"])>0 else "—","Последние 20")
				ui._add_stat_card(cards,"ПОПАДАНИЯ В ГОЛОВУ","%.0f%%" % float(recent["hs"]) if int(recent["count"])>0 else "—","Последние 20")
				ui._add_stat_card(cards,"СРЕДНЕЕ УБИЙСТВ","%.1f" % float(recent["avg_kills"]) if int(recent["count"])>0 else "—","Последние 20")
			if not hud_overview:
				ProfileLayout.history(ui,analysis,p)
			_profile_matches(ui,analysis,p,unified_faceit,recorded_entries)
			if unified_faceit:
				# Keep comparison in About; the match archive has its own destination.
				ProfileLayout.compare(ui,about_tail,p,page_ladder,rank,row_context)
				if relations!=null: _faceit_relationships(ui,relations,p,id,row_context)
				_faceit_account_reports(ui,extra,id)
			var season: VBoxContainer = ui._card(account_second if unified_faceit else extra,"СЕЗОН FACEIT","",0)
			Dossier.caption_row(season,"Сезон",str(Rules.season_number(ui.career)))
			Dossier.caption_row(season,"Изменение ELO","%+d"%Rules.season_gain(ui.career,p))
			if preload("res://scripts/faceit_season_ui.gd").Awards.honors(ui.career,id).is_empty():
				Dossier.line(season,"Сезонных наград пока нет.",15,Dossier.MUTED)
			FaceitSeasonUI.profile(ui,season,id)
			# The controlled player's profile keeps role-specific practice and
			# the familiar rest action; other players remain read-only.
			if training_index>=0:
				RolesModule.role_card(ui,training,p,true,true)
				Friendships.condition_card(ui,training_second,p,true)
				ScoutHUD.own_elo_history(ui,training_second,p,verification)
		"CAREER":
			if not compact_history: ProfileLayout.career(ui,right,p)
			if not bool(p.get("is_alias",false)):
				Connections._life_profile(ui,profile_content,p)
			if not compact_history:
				var honors: VBoxContainer = ui._card(profile_content,"НАГРАДЫ КАРЬЕРЫ","",0)
				AwardsUI.profile(ui,honors,id)
				FaceitSeasonUI.profile(ui,honors,id)
		"SOCIAL":
			_profile_social(ui,RuntimeUI.bounded_list(right,260,"ProfileRelationList"),p,id)
			if id!="you":
				var state := Rules.social(ui.career)
				var rival := Memories.dictionary(state["rivals"].get(id))
				if int(rival.get("played",0))>0:
					Rivals._rival_card(ui,analysis,state,id,rival)
				else:
					analysis.add_child(ui._label("Очные встречи пока не записаны." if ui.ui_language=="ru" else "No head-to-head matches recorded yet.",13,MUTED,false))
			if _recognition_available(ui,id):
				ModerationModule.account_inquiry(ui,extra,id,false)
			if id!="you" and Accounts.encountered(ui.career,id):
				ModerationModule.report_panel(ui,extra,id)
		_:
			if id=="you":
				ProfileLayout.role_radar(ui,extra,p)
				ProfileLayout.attributes(ui,right,development,p)
			else:
				_scouted_attributes(ui,right,p,development,id)
			if ui.faceit_workspace:
				ProfileLayout.history(ui,analysis,p)
				ProfileLayout.compare(ui,analysis,p,World.account_ladder(ui.career),rank)
			else:
				ProfileLayout.CharacterLinks.pro_card(ui,analysis,p,ProfileLayout.club_tag(ui.career,p),recorded_maps)
				ProfileLayout.match_desk(ui,analysis,p,recorded_maps,true)
			if ui.faceit_workspace and id=="you" and Accounts.signed_in(ui.career):
				var profile_side := VBoxContainer.new()
				profile_side.custom_minimum_size.x = 225
				profile_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				columns.add_child(profile_side)
				Portal.profile_sidebar(ui,profile_side)
			if id=="you": ProfileLayout.map_knowledge(ui,maps,development)
			# Keep the existing role training and rest actions available to the controlled player.
			if id=="you":
				RolesModule.role_card(ui,training,p,true)
				Friendships.condition_card(ui,training,p,true)

static func _scouted_attributes(ui,parent: Control,p: Dictionary,development: Dictionary,id: String,verification: Dictionary={},person_visible: bool=false) -> void:
	# Never expose a prior identity through an alternate account before its creation.
	var first_day:=maxi(1,int(p.get("account_created",1))) if bool(p.get("is_alias",false)) else 1
	ScoutHUD.build(ui,parent,development,id,first_day,p,verification,person_visible)

# The unified FACEIT profile reuses all existing social actions and permissions.
static func _faceit_relationships(ui,parent: Control,p: Dictionary,id: String,row_context: Dictionary) -> void:
	var content := HFlowContainer.new()
	content.add_theme_constant_override("h_separation",10)
	content.add_theme_constant_override("v_separation",8)
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(content)
	var social := VBoxContainer.new()
	social.custom_minimum_size.x=300
	social.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	social.size_flags_stretch_ratio=1.2
	content.add_child(social)
	_profile_social(ui,social,p,id,row_context)
	if id!="you":
		var history := VBoxContainer.new()
		history.custom_minimum_size.x=300
		history.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		content.add_child(history)
		var state := Rules.social(ui.career)
		var rival := Memories.dictionary(state["rivals"].get(id))
		if int(rival.get("played",0))>0:
			Rivals._rival_card(ui,history,state,id,rival)
		else:
			var empty: VBoxContainer=ui._card(history,"Очные встречи" if ui.ui_language=="ru" else "Head-to-head","",0)
			empty.add_child(ui._label("Очные встречи пока не записаны." if ui.ui_language=="ru" else "No head-to-head matches recorded yet.",13,MUTED,false))

# Personal memory remains available across account switches, but does not
# grant the active account friendship or reporting privileges.
static func _recognition_available(ui,id: String) -> bool:
	if id.is_empty() or id=="you": return false
	if Accounts.encountered(ui.career,id): return true
	if not ui.faceit_workspace: return false
	var uid:=BoostEvidence.account_uid(ui.career,World.profile(ui.career,id))
	var raw_history: Variant=ui.career.get("faceit_history",[])
	if uid.is_empty(): return false
	var day:=int(ui.career.get("day",1))
	if EncounterMemory.has_encounter(ui.career,"you",uid,raw_history if raw_history is Array else [],day): return true
	if not DisclosureHistory.comparison(ui.career,"you",uid)["first_days"].is_empty(): return true
	var known:=BoostEvidence.Suspicion.summary(ui.career,"you",uid,day)
	return int(known["support"])+int(known["counter"])+int(known["rumors"])+int(known.get("ambiguous",0))>0

static func _faceit_account_reports(ui,parent: Control,id: String) -> void:
	if _recognition_available(ui,id):
		ModerationModule.account_inquiry(ui,parent,id,false)
	if id!="you" and Accounts.encountered(ui.career,id):
		ModerationModule.report_panel(ui,parent,id)

static func _profile_social(ui, parent: Control, p: Dictionary, id: String, row_context: Dictionary = {}) -> void:
	var info: VBoxContainer = ui._card(parent, "ДАННЫЕ ИГРОКА", "", 0)
	if id=="you":
		var buttons:=HFlowContainer.new()
		buttons.add_theme_constant_override("h_separation",8)
		buttons.add_theme_constant_override("v_separation",6)
		info.add_child(buttons)
		for group in ["FRIENDS","FOLLOWERS"]:
			var n:=Connections._profile_friend_ids(ui,id).size() if group=="FRIENDS" else Rules.Followers.count(ui.career,Rules.Followers.key(ui.career,id))
			var label:=("Друзья" if group=="FRIENDS" else "Подписчики")+" · "+str(n)
			var open: Button=ui._button(label,Connections._open_connections.bind(ui,id,group),false)
			open.name="DossierRelation"+group
			buttons.add_child(open)
			Dossier.action_width(open,140)
	if id != "you":
		var profile_social:=Rules.social(ui.career)
		info.add_child(ui._label(ui._t("Personality: %s  ·  Relationship: %+d") % [ui._t(Rules.personality(id)), int(profile_social["relationships"].get(id,0))], 13, WHITE, true))
		var friend := Rules.is_friend_in(ui.career,profile_social,id)
		Friendships.friendship_controls(ui,info,id)
		if friend:
			Friendships.friendship_history_panel(ui,info,id,World.current_team_friend_ids(ui.career,"you").has(id))
		var members: Array=load("res://scripts/underground_lfg.gd").members(ui.career,id)
		if not members.is_empty():
			var names := PackedStringArray()
			for member in members:
				names.append(str(World.profile(ui.career,str(member)).get("name",member)))
			info.add_child(ui._label(ui._t("NPC PARTY")+": "+" + ".join(names),12,GREEN,true))
		var join: Button = ui._button("НАЙТИ ПАТИ ИГРОКА",Callable(ui,"_open_npc_parties").bind(id),false)
		join.disabled = ui.match_busy or ui.activity_busy or not ui.party_ids.is_empty()
		info.add_child(join)
		if not ui.social_notice.is_empty():
			info.add_child(ui._label(ui.social_notice,12,MUTED,false))
		var friends_card: VBoxContainer = ui._card(parent,"ДРУЗЬЯ NPC","",0)
		var friends := World.public_npc_friends(ui.career,id)
		for member in friends:
			friends_card.add_child(ui._profile_button(str(member),str(World.profile(ui.career,str(member)).get("name",member)),24,120,"",true,row_context))
		if friends.is_empty():
			friends_card.add_child(ui._label("НЕТ ДРУЗЕЙ NPC",12,MUTED,false))
		if friend:
			info.add_child(ui._button("НАПИСАТЬ", Callable(ui, "_open_social_contact").bind(id), true))
			var joined: bool = id in ui.party_ids
			var invite: Button = ui._button("УДАЛИТЬ ИЗ ПАТИ" if joined else "ПРИГЛАСИТЬ В ПАТИ",Callable(ui,"_toggle_party").bind(not joined,id),not joined)
			var reason := "PARTY FULL" if not joined and ui.party_ids.size()>=World.PARTY_LIMIT else Rules.party_invite_reason(ui.career,id,false,profile_social)
			invite.disabled = ui.match_busy or ui.activity_busy or (not joined and (not reason.is_empty() or ui.party_ids.size()>=World.PARTY_LIMIT))
			invite.tooltip_text = ui._t(reason) if not reason.is_empty() else invite.text
			info.add_child(invite)
			Friendships.bond_panel(ui, info, id)
		info.add_child(ui._label(ui._t("TEAMMATE REPUTATION: %d / 100") % Rules.reputation(ui.career, id), 13, GREEN, true))
		for kind in ["muted", "blocked"]:
			var enabled: bool = id in profile_social[kind]
			var restriction: Button = ui._button(("СНЯТЬ МУТ" if enabled else "ЗАМЬЮТИТЬ") if kind == "muted" else ("РАЗБЛОКИРОВАТЬ" if enabled else "ЗАБЛОКИРОВАТЬ"), Callable(ui, "_set_npc_restriction").bind(id, kind, not enabled), false)
			restriction.disabled = ui.activity_busy or (ui.match_busy and kind == "blocked")
			info.add_child(restriction)
		var shared: Dictionary = profile_social["shared_matches"].get(id, {})
		var shared_card: VBoxContainer = ui._card(parent, "ИГРАЛИ ВМЕСТЕ", "%d МАТЧЕЙ · %d ПОБЕД" % [int(shared.get("played", 0)), int(shared.get("wins", 0))], 0)
		var rival: Dictionary = Memories.dictionary(profile_social["rivals"].get(id))
		shared_card.add_child(ui._label(ui._t("Against: %d games · %d wins | Disputes: %d") % [int(rival.get("played", 0)), int(rival.get("wins", 0)), int(shared.get("conflicts", 0))], 12, WHITE, true))
		if int(shared.get("rated", 0)) > 0:
			shared_card.add_child(ui._label(ui._t("Average teammate rating: %.2f") % (float(shared.get("rating_sum", 0.0)) / int(shared["rated"])), 12, WHITE, true))
		var feedback := HFlowContainer.new()
		shared_card.add_child(feedback)
		for positive in [true, false]:
			var vote: Button = ui._button("ПОХВАЛИТЬ КОМАНДНУЮ ИГРУ" if positive else "ОТРИЦАТЕЛЬНО ОЦЕНИТЬ КОМАНДНУЮ ИГРУ", Callable(ui, "_rate_teammate").bind(id, positive), positive)
			vote.disabled = ui.match_busy or ui.activity_busy or not Rules.can_rate(ui.career, id)
			feedback.add_child(vote)
		var entries: Array = shared.get("recent", []).duplicate()
		entries.reverse()
		for entry in entries:
			shared_card.add_child(ui._label(ui._t("Day %d · %s · %s %s · %s · %s") % [int(entry["day"]), entry["map"], "WIN" if entry["won"] else "LOSS", entry.get("score", ""), entry.get("role", ""), entry.get("reaction", "")], 12, MUTED, false))
	else:
		Lobby.season_summary(ui, info)

static func _profile_matches(ui, parent: Control, p: Dictionary, fill_viewport: bool = false, resolved: Dictionary={}) -> void:
	var history: Array = p.get("history", [])
	var entries: Dictionary={}
	for i in range(history.size()-1,-1,-1):
		if entries.size()>=20: break
		if not history[i] is Dictionary: continue
		var entry: Dictionary = resolved[i] if resolved.has(i) else MatchDetails.history_entry(ui,p,i)
		# Older history can lack headshots or the final result.
		# Keep it reviewable without inventing unavailable stats.
		if not entry.has("map") or not (entry.has("kills") or entry.has("score") or entry.has("profile_match_id") or entry.has("prehistory_id")): continue
		entries[i]=entry

	var log: VBoxContainer = ui._card(parent, "ПОСЛЕДНИЕ МАТЧИ", "ПОСЛЕДНИЕ 20 УЧТЁННЫХ РЕЗУЛЬТАТОВ", 0)
	var rows := RuntimeUI.bounded_list(log,185,"ProfileRecentMatches")
	if fill_viewport:
		# This tab is exclusively the match archive. All rows remain clickable;
		# resizing only changes page boundaries, not the history or its order.
		rows.get_parent().fit_to_viewport(ui.page_scroll,24.0)
	if entries.is_empty():
		log.add_child(ui._label("Пока нет учтённых матчей.",12,MUTED,false))
		return
	var pending:=entries.keys()
	var tabs:=parent.get_parent() as TabContainer
	if not fill_viewport or tabs==null or tabs.get_current_tab_control()==parent:
		# Mixed layouts and a restored active archive must be complete now.
		_append_match_rows(ui,rows,p,entries,pending,false)
		return

	# The hidden FACEIT archive has up to 20 full-width buttons and hundreds of
	# controls. Spread mounting over frames, not one spike on the next tab click.
	# An early activation drains the remaining rows before drawing that tab.
	tabs.tab_changed.connect(func(index: int):
		if index>=0 and tabs.get_tab_control(index)==parent and not pending.is_empty():
			_append_match_rows(ui,rows,p,entries,pending,true))
	_prepare_hidden_matches(ui,rows,p,entries,pending)

static func _prepare_hidden_matches(ui,rows: Control,p: Dictionary,entries: Dictionary,pending: Array) -> void:
	var tree:=rows.get_tree()
	while not pending.is_empty():
		await tree.process_frame
		if not is_instance_valid(rows) or not rows.is_inside_tree() or rows.is_queued_for_deletion(): return
		# Soft budget, always finish the current button. No timers or polling
		# remain after the final row; leaving the page discards unfinished work.
		_append_match_rows(ui,rows,p,entries,pending,true,Time.get_ticks_usec()+1400)

# Each value carries its own caption: a party tag in old rows cannot shift
# it underneath a different heading. Enlarged narrow type keeps its full ink.
static func _dossier_match_cell(ui,row: HBoxContainer,value: Label,key: String,caption: String,extent: float) -> void:
	var cell:=VBoxContainer.new()
	cell.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	cell.add_theme_constant_override("separation",1)
	cell.custom_minimum_size.x=extent
	row.add_child(cell)
	var heading:=Dossier.line(cell,caption,11,Dossier.MUTED,true)
	Dossier.natural(heading)
	heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	value.name="DossierHistory"+key
	value.custom_minimum_size.x=0
	cell.add_child(value)
	Dossier.natural(value)

static func _append_match_rows(ui,rows: Control,p: Dictionary,entries: Dictionary,pending: Array,polish: bool,deadline: int=0) -> void:
	while not pending.is_empty():
		var i: int=pending.pop_front()
		var entry: Dictionary=entries[i]
		var tint := Editorial.outcome(entry)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",6)
		var result: Label=ui._label(("W" if bool(entry["won"]) else "L") if entry.get("won") is bool else "—",12,tint,true)
		result.custom_minimum_size.x=23
		result.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		Editorial.cell(result,tint,i,false,true)
		row.add_child(result)
		var thumb := Art.view(Art.map_art(str(entry.get("map",""))),Vector2(58,38))
		thumb.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		thumb.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		row.add_child(thumb)
		var map_info:=VBoxContainer.new()
		map_info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		map_info.add_theme_constant_override("separation",1)
		row.add_child(map_info)
		var map_label: Label=ui._label(str(entry.get("map","—")).capitalize(),13,WHITE,true)
		map_label.autowrap_mode=TextServer.AUTOWRAP_OFF
		map_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		map_info.add_child(map_label)
		var date_label:=MatchTimeFinish.match_time(map_info,entry,ui.ui_language=="ru")
		date_label.name="ProfileHistoryMatchTime%d"%i
		var score_label: Label=ui._label(str(entry.get("score","—")),12,tint,true)
		score_label.custom_minimum_size.x=45
		score_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		if ui.faceit_workspace:
			row.add_theme_constant_override("separation",12)
			_dossier_match_cell(ui,row,score_label,"Score","СЧЁТ",79)
		else:row.add_child(score_label)
		var kd: Label=ui._label("%s / %s"%[str(entry.get("kills","—")),str(entry.get("deaths","—"))],12,WHITE,false)
		kd.custom_minimum_size.x=52
		kd.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		if ui.faceit_workspace:_dossier_match_cell(ui,row,kd,"KD","K/D",84)
		else:row.add_child(kd)
		var rating: Variant=entry.get("rating")
		var valid: bool=(rating is int or rating is float) and is_finite(float(rating)) and float(rating)>=0.0
		var rtg: Label=ui._label("%.2f"%float(rating) if valid else "—",12,Editorial.WIN if valid and float(rating)>=1.15 else WHITE,true)
		rtg.custom_minimum_size.x=40
		rtg.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		if ui.faceit_workspace:_dossier_match_cell(ui,row,rtg,"Rating","RTG",70)
		else:row.add_child(rtg)
		MatchDetails.wrap(ui,rows,row,p,entry,i,60.0)
		if polish:
			# These rows were added after _show_page's normal finishing pass.
			var button:=rows.get_child(-1)
			RuntimeUI.stabilize_layout(button)
			ConnectionPalette.faceit_controls(button)
		if deadline>0 and Time.get_ticks_usec()>=deadline: return
