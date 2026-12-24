extends RefCounted

const TrainingView = preload("res://scripts/training/training_view.gd")
const ProSceneView = preload("res://scripts/career_ui/pro_scene.gd")
const PersonalNews = preload("res://scripts/personal_news.gd")
const ProStatsUI = preload("res://scripts/pro_stats_ui.gd")
const HLTVTeams = preload("res://scripts/hltv_teams/controller.gd")
const ProLiveUI = preload("res://scripts/pro_live_match_ui.gd")
const CyberDesign = preload("res://scripts/cyber_design.gd")
const FaceitAccounts = preload("res://scripts/faceit_accounts.gd")
const StatsUI = preload("res://scripts/stats_ui.gd")
const ClubMarketUI = preload("res://scripts/club_market_ui.gd")
const InterfaceUI = preload("res://scripts/interface_ui.gd")
const AimUI = preload("res://scripts/aim_hub_ui.gd")
const DMUI = preload("res://scripts/cybershoke_ui.gd")
const FaceitUI = preload("res://scripts/faceit_ui.gd")
const TournamentUI = preload("res://scripts/tournament_ui.gd")
const AwardsUI = preload("res://scripts/awards_ui.gd")
const FaceitSeasonUI = preload("res://scripts/faceit_season_ui.gd")
const TEXT := InterfaceUI.TEXT


static func render(ui: Control, page_id: String) -> void:
	var team_directory:=HLTVTeams.handles(ui,page_id)
	HLTVTeams.shell(ui,team_directory)
	if not team_directory and CyberDesign.is_hltv(page_id) and page_id!="PRO_LIVE":
		HLTVTeams.secondary(ui,page_id)
	match page_id:
		"FACEIT":
			ui.top_title.text = "FACEIT MATCHMAKING"
			ui._build_faceit()
		"CS_UPDATES":
			ui.top_title.text = "CS 2 UPDATES"
			load("res://scripts/cs_updates_ui.gd").build(ui)
		"CYBERSHOKE":
			ui.top_title.text = "CYBERSHOKE"
			DMUI.build(ui,not ui.live_page_refreshing)
		"AIM":
			ui.top_title.text = "AIM HUB"
			AimUI.build(ui)
		"PROFILE":
			ui.top_title.text = "FACEIT PROFILE"
			FaceitUI.profile(ui)
		"LIVE":
			ui.top_title.text = "LIVE MATCHES"
			ui._build_live_matches()
		"SOCIAL":
			ui.top_title.text = "FRIENDS" if ui.faceit_workspace else "LINK"
			if not ui.faceit_workspace:
				FaceitUI.link_guest(ui)
			elif FaceitAccounts.signed_in(ui.career):
				FaceitUI.social(ui)
				# FACEIT friends stay inside the competitive workspace.
			else:
				ui._add_page_header("ECS / ОБЩЕНИЕ","FRIENDS" if ui.faceit_workspace else "LINK","")
				var login: VBoxContainer = ui._card(ui.page_container,"FRIENDS" if ui.faceit_workspace else "LINK","",0)
				login.add_child(ui._label("Войди в FACEIT, чтобы пользоваться друзьями и сообщениями.",14,TEXT,false))
				login.add_child(ui._button("FACEIT",Callable(ui,"_set_faceit_tab").bind("ACCOUNTS"),true))
		"LADDER":
			ui.top_title.text = "FACEIT LADDER"
			StatsUI.build_ladder(ui)
		"STATS":
			ui.top_title.text = "FACEIT · СТАТИСТИКА"
			StatsUI.build_stats(ui)
		"TOURNAMENTS":
			ui.top_title.text = "HLTV · Турниры"
			TournamentUI.build(ui)
		"AWARDS":
			ui.top_title.text = "LINK · НАГРАДЫ"
			AwardsUI.build(ui,FaceitUI.link_page(ui,"AWARDS"))
		"FACEIT_MONTHLY":
			ui.top_title.text = "FACEIT · РЕЙТИНГ МЕСЯЦА"
			load("res://scripts/faceit_monthly_ladder_ui.gd").build(ui)
		"FACEIT_SEASON":
			ui.top_title.text = "FACEIT SEASON TOP 20"
			FaceitSeasonUI.build(ui)
		"DARKNET":
			ui.top_title.text = "ДАРКНЕТ"
			load("res://scripts/darknet_ui.gd").open_site(ui)
		"PC_STORE":
			ui.top_title.text = "PC Store"
			load("res://scripts/pc_store_page.gd").build(ui)
		"HOUSING":
			ui.top_title.text = "Переезд и покупка квартир"
			load("res://scripts/housing_page.gd").build(ui)
		"SKIN_MARKET":
			ui.top_title.text = "ТОРГОВАЯ ПЛОЩАДКА"
			load("res://scripts/skin_market_ui.gd").open_site(ui)
		"MARKET":
			ui.top_title.text = "CLUB MARKET"
			ClubMarketUI.build(ui)
		"CLUBS":
			ui.top_title.text = "CLUB RANKINGS"
			if team_directory: HLTVTeams.build(ui)
			else: TournamentUI.clubs(ui)
		"SCRIMS":
			ui.top_title.text = "Праки"
			load("res://scripts/scrims_ui.gd").build(ui)
		"CAREER":
			ui.top_title.text = "HLTV · КОНТРАКТЫ"
			ui._build_career()
		"CALENDAR":
			ui.top_title.text = "CALENDAR"
			ui._build_calendar()
		"NEWS":
			ui.top_title.text = "LINK · ЛИЧНЫЕ СОБЫТИЯ"
			PersonalNews.build(ui,FaceitUI.link_page(ui,"NEWS"))
		"INBOX":
			ui.top_title.text = "ПОЧТА"
			ui._build_inbox()
		"MENU":
			ui.top_title.text = "INTERFACE SETTINGS"
			ui._build_menu()
		"ROSTER":
			ui.top_title.text = "YOUR SQUAD"
			ProSceneView.build_roster(ui)
		"PRO_STATS":
			ui.top_title.text = "PRO STATS"
			ProStatsUI.build(ui)
		"PRO_LIVE":
			ui.top_title.text = "HLTV · LIVE MATCH"
			ProLiveUI.build(ui,ui.page_container,ui.pro_live_session,ui.pro_live_stage)
		"SCENE":
			ui.top_title.text = "HLTV · ПРО-СЦЕНА"
			if team_directory: HLTVTeams.build(ui)
			else: ProSceneView.build(ui)
		"TRAINING":
			ui.top_title.text = "AIM HUB · РАЗВИТИЕ"
			TrainingView.build(ui)
		_:
			ui.active_page = "OVERVIEW"
			ui._apply_page_theme(ui.active_page)
			ui.top_title.text = "НОВАЯ ВКЛАДКА"
			ui._build_overview()
