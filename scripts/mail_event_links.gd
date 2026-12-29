extends RefCounted

const Views = preload("res://scripts/career_ui/views.gd")
## An inbox link is a view request, not a second settlement, registration
## or automatic login. Re-resolve saved identities on click as well as draw.
const Mail = preload("res://scripts/player_mail.gd")
const Cases = preload("res://scripts/skin_cases.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const DMMaps = preload("res://scripts/dm_view/maps/catalog.gd")

static func _link(key: String,caption: String,note: String="") -> Dictionary:
	return {"key":key,"caption":caption,"note":note}

static func _cup(c: Dictionary,terms: Dictionary) -> Dictionary:
	var cups: Dictionary=c.get("tournaments",{})
	for source in ["events","archive"]:
		for item in cups.get(source,[]):
			if item is Dictionary and str(item.get("tier",""))==str(terms.get("tier","?")) and int(item.get("start",0))==int(terms.get("start",-1)) and int(item.get("edition",0))==int(terms.get("edition",-1)):
				return item
	return {}

static func _has_skin(c: Dictionary,uid: String,skin: String) -> bool:
	var market: Dictionary=c.get("skin_market",{})
	var items = market.get("own",[]) if uid=="faceit_you_main" else market.get("account_items",{}).get(uid,[])
	return not skin.is_empty() and items is Array and items.has(skin)

static func _trial(c: Dictionary,m: Dictionary) -> bool:
	var trial: Dictionary=c.get("pro_career",{}).get("trial",{})
	var expires:=int(m.get("terms",{}).get("expires",0))
	return not bool(trial.get("offer",false)) and trial.get("tag") == m.get("tag","") and expires==int(trial.get("expires",-1)) and int(c.get("day",1))<expires

static func destination(ui,m: Dictionary) -> Dictionary:
	var c: Dictionary=ui.career
	var terms: Dictionary=m.get("terms",{})
	var subject:=str(m.get("subject",""))
	match subject:
		"TRIAL_CALENDAR":
			if _trial(c,m): return _link("trial","Показать в календаре")
			return _link("history","История карьеры","Этот просмотр завершён.")
		"CUP_LINEUP","CUP_DRAW":
			var event:=_cup(c,terms)
			if event.is_empty(): return _link("cups","Все турниры","Выпуск турнира уже не хранится в архиве.")
			return _link("cup","Итоги турнира" if event.get("finished",false) else "Сетка турнира")
		"CALENDAR_WEEK":
			var rows:=Mail.week_records(c,int(terms.get("first",0)),int(terms.get("last",0)))
			if rows.is_empty(): return _link("journal","Журнал занятий","В журнале уже нет записей этой недели.")
			return _link("week","Матчи недели","В журнале сохранилась часть записей." if rows.size()<int(terms.get("count",0)) else "")
		"MEDICAL_INJURY","MEDICAL_RETURNED","MEDICAL_RECOVERED": return _link("health","Состояние сегодня")
		"SALARY": return _link("money","Баланс и заработок")
		"DM_PRO_ONLINE":
			# Keep the old message as it was sent. The action names the
			# live map replacing its retired server slot instead.
			var written := str(terms.get("map",m.get("tag",""))).strip_edges().to_lower()
			var target := DMMaps.server_for(written)
			if written in ["ancient","de_ancient"] and target>=0 and target<DMMaps.IDS.size() and DMMaps.IDS[target]==DMMaps.DUST:
				var replacement := str(DMMaps.TITLES[target])
				return _link("servers","Открыть "+replacement,"Ancient заменён на "+replacement+". Состав сервера мог измениться.")
			return _link("servers","Проверить сервер DM","Состав сервера мог измениться.")
		"DM_ELITE_DROP","FACEIT_ELO_REFUND","FACEIT: ELO correction","FACEIT_ELO_REVOKED":
			var uid:=Cases.account_uid(c)
			var recorded:=str(terms.get("account_uid",""))
			if uid.is_empty() or (not recorded.is_empty() and recorded!=uid):
				return _link("accounts","Аккаунты FACEIT","Войди в аккаунт, которому адресовано письмо.")
			if subject=="DM_ELITE_DROP":
				var skin:=str(terms.get("skin",m.get("tag","")))
				if _has_skin(c,uid,skin): return _link("skin","Предмет в инвентаре")
				return _link("inventory","Открыть инвентарь","Предмета нет в текущем инвентаре." if not recorded.is_empty() else "Показан текущий аккаунт.")
			if not ui._faceit_can_resume(): return _link("accounts","Войти на FACEIT","После входа открой раздел «Жалобы».")
			return _link("reports","Решение FACEIT","Показаны дела текущего аккаунта." if recorded.is_empty() else "")
		"AIM_MONTHLY_RESULT":
			for month in c.get("aim_monthly",{}).get("archives",[]):
				if month is Dictionary and int(month.get("start",0))==int(terms.get("month",-1)): return _link("aim","Итоги этого месяца")
			return _link("aim_current","Ладдер AIM","В архиве нет данных за этот месяц.")
		"DM_MONTHLY_RESULT":
			var archive: Dictionary=c.get("cybershoke",{}).get("season_awards",{}).get("archive",{})
			if archive.has(str(int(terms.get("month",-1)))): return _link("dm","Итоги этого сезона")
			return _link("dm_current","Рейтинг DM","В архиве нет данных за этот сезон.")
		"NETWORK_INTRO":
			if Mail.opportunity(c,m).is_empty(): return {}
			if not ui._faceit_can_resume() or Cases.account_uid(c)!="faceit_you_main": return _link("accounts","Аккаунты FACEIT","Для ответа нужен основной аккаунт.")
			return _link("friends","Входящие заявки FACEIT")
		"TEAM OFFER": return _link("amateur","Любительская сцена")
		"CONTRACT_OFFER","TRIAL_INVITE":
			if not Mail.opportunity(c,m).is_empty(): return _link("offers","Сравнить условия")
			return _link("history","История карьеры")
		"BIRTHDAY","WELCOME_MAIL": return _link("money","Сводка карьеры")
	if m.get("kind")=="CAREER": return _link("history","История карьеры")
	return {}

static func open(ui,id: int,expected: String) -> void:
	if ui.active_page!="INBOX" or ui.mail_selected!=id or ui.match_busy or ui.activity_busy or ui.planner_running or ui.dm_waiting or ui.role_selecting or ui.room_open: return
	var c: Dictionary=ui.career
	var m:=Mail.find(c,id)
	if m.is_empty() or destination(ui,m).get("key","")!=expected:
		ui._mail_refresh()
		return
	var terms: Dictionary=m.get("terms",{})
	match expected:
		"accounts":
			ui.faceit_workspace=true
			ui.faceit_login_required=not ui._faceit_can_resume()
			ui._set_faceit_tab("ACCOUNTS")
		"reports":
			ui.faceit_workspace=true
			ui.faceit_login_required=false
			ui.set_meta("mail_case_number",int(terms.get("case",0)))
			ui._set_faceit_tab("REPORTS")
		"friends": ui._open_faceit_social("INCOMING")
		"history","money","offers","amateur":
			ui.set_meta("cyber_career_tab",{"history":"HISTORY","money":"PROGRESS","offers":"DYNAMICS","amateur":"AMATEUR"}[expected])
			if expected=="offers":
				ui.set_meta("CareerDynamicsViews",1)
				ui.set_meta("career_offer_filter","TRIALS" if m.kind=="TRIAL" else "CONTRACTS")
				# Mail.opportunity validates the exact, still-open entry above.
				ui.set_meta("contracts_mail_offer","%s/%s/%d"%[m.kind,str(m.get("tag","")),int(m.get("expires",-1))])
			elif expected=="amateur": ui.set_meta("contracts_amateur_section","PROMOTION")
			elif expected=="history":
				ui.set_meta("career_history_view",1)
				ui.set_meta("career_log_page_1",0)
			ui._open_career_page("CAREER")
		"health","trial","week","journal":
			ui.section_preferences["CALENDAR"]={"trial":"WEEK","health":"TODAY","week":"HISTORY","journal":"HISTORY"}[expected]
			if expected=="trial": ui.set_meta("calendar_mail_preview",int(terms["expires"])-1)
			if expected in ["week","journal"]:
				ui.set_meta("calendar_history_page",0)
				ui.set_meta("calendar_history_filter","ALL")
				if expected=="week": ui.set_meta("calendar_mail_week",Vector2i(int(terms.first),int(terms.last)))
			ui._open_career_page("CALENDAR")
		"aim","aim_current":
			ui.set_meta("aim_monthly_view",2 if expected=="aim" else 0)
			if expected=="aim":
				ui.set_meta("aim_monthly_archive_start",int(terms["month"]))
				ui.set_meta("aim_monthly_archive_page",0)
				ui.set_meta("aim_monthly_archive_table",1)
			ui._aim_switch_tab("MONTHLY")
		"servers":
			var map_name:=str(terms.get("map",m.get("tag",""))).to_upper()
			var server := preload("res://scripts/dm_view/maps/catalog.gd").server_for(map_name)
			if server >= 0: ui.dm_server = server
			ui._dm_tab("SERVERS")
		"dm","dm_current":
			ui.set_meta("dm_season_month",int(terms["month"]) if expected=="dm" else Calendar.Dates.month_bounds(int(c["day"])).x)
			ui.set_meta("dm_season_page",0)
			ui.set_meta("dm_season_query","")
			ui._dm_tab("SEASON")
		"skin","inventory":
			var view:={"view":"inventory","page":0}
			if expected=="skin":
				view["selected"]=str(terms.get("skin",m.get("tag","")))
				view["query"]=str(terms.get("name",m.get("detail","")))
			ui.set_meta("skin_market_view_state",view)
			ui._open_career_page("SKIN_MARKET")
		"cup","cups":
			var event:=_cup(c,terms)
			if event.get("finished",false):
				Views.TournamentUI._results(ui,event)
			else:
				ui.set_meta("TournamentWorkspace",1 if expected=="cup" else 0)
				ui.set_meta("cup_filter_1",1+Views.TournamentUI.TIERS.find(str(terms.get("tier",""))))
				ui._open_career_page("TOURNAMENTS")
