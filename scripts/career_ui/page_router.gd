extends RefCounted

const CyberDesign = preload("res://scripts/cyber_design.gd")
const FaceitAccounts = preload("res://scripts/faceit_accounts.gd")
const InterfaceUI = preload("res://scripts/interface_ui.gd")
const Views = preload("res://scripts/career_ui/views.gd")
const TEXT := InterfaceUI.TEXT


static func render(ui: Control, page_id: String, startup: SceneTree=null) -> void:
	var team_directory:=false
	var hltv:=CyberDesign.is_hltv(page_id)
	# Leaving the full-width directory still needs to restore the gutters.
	if hltv or page_id in ["PRO_STATS","CLUBS","SCENE"] or ui.page_container.get_parent().has_meta("hltv_full_width"):
		team_directory=Views.HLTVTeams.handles(ui,page_id)
		Views.HLTVTeams.shell(ui,team_directory)
		if not team_directory and hltv and page_id!="PRO_LIVE":
			Views.HLTVTeams.secondary(ui,page_id)
	match page_id:
		"FACEIT":
			ui.top_title.text = "FACEIT MATCHMAKING"
			ui._build_faceit()
		"MY_CAREER":
			ui.top_title.text = "Моя карьера"
			var profile := preload("res://scripts/my_career/page.gd").new()
			ui.page_container.add_child(profile)
			profile.build(ui)
		"ACHIEVEMENTS":
			ui.top_title.text = "Грани · Достижения"
			var collection: Control = Views.GraniPage.new()
			ui.page_container.add_child(collection)
			collection.build(ui)
		"CS_UPDATES":
			ui.top_title.text = "CS 2 UPDATES"
			load("res://scripts/cs_updates_ui.gd").build(ui)
		"CYBERSHOKE":
			ui.top_title.text = "CYBERSHOKE"
			Views.DMUI.build(ui,not ui.live_page_refreshing)
		"AIM":
			ui.top_title.text = "AIM HUB"
			Views.AimUI.build(ui)
		"PROFILE":
			ui.top_title.text = "FACEIT PROFILE"
			Views.FaceitUI.profile(ui)
		"LIVE":
			ui.top_title.text = "LIVE MATCHES"
			ui._build_live_matches()
		"SOCIAL":
			ui.top_title.text = "FRIENDS" if ui.faceit_workspace else "LINK"
			if not ui.faceit_workspace:
				Views.FaceitUI.link_guest(ui)
			elif FaceitAccounts.signed_in(ui.career):
				Views.FaceitUI.social(ui)
				# FACEIT friends stay inside the competitive workspace.
			else:
				ui._add_page_header("ECS / ОБЩЕНИЕ","FRIENDS" if ui.faceit_workspace else "LINK","")
				var login: VBoxContainer = ui._card(ui.page_container,"FRIENDS" if ui.faceit_workspace else "LINK","",0)
				login.add_child(ui._label("Войди в FACEIT, чтобы пользоваться друзьями и сообщениями.",14,TEXT,false))
				login.add_child(ui._button("FACEIT",Callable(ui,"_set_faceit_tab").bind("ACCOUNTS"),true))
		"LADDER":
			ui.top_title.text = "FACEIT LADDER"
			Views.StatsUI.build_ladder(ui)
		"STATS":
			ui.top_title.text = "FACEIT · СТАТИСТИКА"
			Views.StatsUI.build_stats(ui)
		"TOURNAMENTS":
			ui.top_title.text = "HLTV · Турниры"
			Views.TournamentUI.build(ui)
		"AWARDS":
			ui.top_title.text = "LINK · НАГРАДЫ"
			Views.AwardsUI.build(ui,Views.FaceitUI.link_page(ui,"AWARDS"))
		"FACEIT_MONTHLY":
			ui.top_title.text = "FACEIT · РЕЙТИНГ МЕСЯЦА"
			load("res://scripts/faceit_monthly_ladder_ui.gd").build(ui)
		"FACEIT_SEASON":
			ui.top_title.text = "FACEIT SEASON TOP 20"
			Views.FaceitSeasonUI.build(ui)
		"DARKNET":
			ui.top_title.text = "ДАРКНЕТ"
			Views.DarknetUI.open_site(ui)
		"DELIVERY":
			ui.top_title.text = "Доставка еды"
			var delivery: Control = Views.DeliveryPage.new()
			delivery.game = ui
			ui.page_container.add_child(delivery)
		"PC_STORE":
			ui.top_title.text = "PC Store"
			load("res://scripts/pc_store_page.gd").build(ui)
		"HOUSING":
			ui.top_title.text = "Переезд и покупка квартир"
			load("res://scripts/housing_page.gd").build(ui)
		"CASE_RUSH":
			ui.top_title.text = "CASE RUSH"
			var rush = load("res://scripts/case_rush.gd").new()
			ui.page_container.add_child(rush)
			rush.build(ui)
		"SKIN_MARKET":
			ui.top_title.text = "ТОРГОВАЯ ПЛОЩАДКА"
			load("res://scripts/skin_market_ui.gd").open_site(ui)
		"MARKET":
			ui.top_title.text = "CLUB MARKET"
			Views.ClubMarketUI.build(ui)
		"CLUBS":
			ui.top_title.text = "CLUB RANKINGS"
			if team_directory: Views.HLTVTeams.build(ui)
			else: Views.TournamentUI.clubs(ui)
		"SCRIMS":
			ui.top_title.text = "Праки"
			if ui.scrim_live!=null: ui.scrim_live.build(ui)
			else: load("res://scripts/scrims_ui.gd").build(ui)
		"CAREER":
			ui.top_title.text = "HLTV · КОНТРАКТЫ"
			ui._build_career()
		"CALENDAR":
			ui.top_title.text = "CALENDAR"
			ui._build_calendar()
		"NEWS":
			ui.top_title.text = "LINK · ЛИЧНЫЕ СОБЫТИЯ"
			Views.PersonalNews.build(ui,Views.FaceitUI.link_page(ui,"NEWS"))
		"INBOX":
			ui.top_title.text = "ПОЧТА"
			ui._build_inbox()
		"MENU":
			ui.top_title.text = "INTERFACE SETTINGS"
			ui._build_menu()
		"ROSTER":
			ui.top_title.text = "YOUR SQUAD"
			Views.ProSceneView.build_roster(ui)
		"PRO_STATS":
			ui.top_title.text = "PRO STATS"
			Views.ProStatsUI.build(ui)
		"PRO_LIVE":
			ui.top_title.text = "HLTV · LIVE MATCH"
			Views.ProLiveUI.build(ui,ui.page_container,ui.pro_live_session,ui.pro_live_stage)
		"SCENE":
			ui.top_title.text = "HLTV · ПРО-СЦЕНА"
			if team_directory: Views.HLTVTeams.build(ui)
			else: Views.ProSceneView.build(ui)
		"TRAINING":
			ui.top_title.text = "AIM HUB · РАЗВИТИЕ"
			Views.TrainingView.build(ui)
		_:
			ui.active_page = "OVERVIEW"
			ui._apply_page_theme(ui.active_page)
			ui.top_title.text = "НОВАЯ ВКЛАДКА"
			if startup!=null: await ui.overview_controller._build_overview(startup)
			else: ui._build_overview()
