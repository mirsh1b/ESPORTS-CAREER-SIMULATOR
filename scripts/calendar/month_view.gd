extends RefCounted

const CyberDesign = preload("res://scripts/cyber_design.gd")
const AmateurCircuit = preload("res://scripts/amateur_circuit.gd")
const ContractData = preload("res://scripts/career_contract_data.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const GameData = preload("res://scripts/game_data.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Planner = preload("res://scripts/career_planner.gd")
const PlannerUI = preload("res://scripts/career_planner_ui.gd")
const CalendarUI = preload("res://scripts/calendar_ui.gd")
const DM = preload("res://scripts/cybershoke.gd")
const FaceitRules = preload("res://scripts/faceit_rules.gd")
const Tournaments = preload("res://scripts/tournaments.gd")


# Recreate only the month panel when a plan changes. The live editor and
# its spin boxes remain mounted, preserving focus and unsaved draft values.
static func build(ui: Control, week_page: Control, defer_controls: bool = false) -> void:
	for child in week_page.get_children():
		week_page.remove_child(child)
		child.queue_free()
	if week_page.has_meta("calendar_month_view_seed"): week_page.remove_meta("calendar_month_view_seed")
	ui.set_meta("calendar_month_dirty",false)
	ui.set_meta("calendar_month_rendered_day",int(ui.career["day"]))
	var s := Calendar.state(ui.career)
	var today := int(ui.career["day"])
	var month_bounds := Calendar.Dates.month_bounds(today)
	var licensed := Planner.has_coach(ui.career)
	var development := Attributes.ensure(ui.career)
	var rows: Array = []
	var ps := ContractData.state(ui.career)
	Tournaments.state(ui.career)
	var activity_counts := {}
	for entry in s["history"]:
		if entry is Dictionary:
			var key := int(entry.get("day",0))
			activity_counts[key] = int(activity_counts.get(key,0))+1
	for day in range(month_bounds.x,month_bounds.y+1):
		var events := PackedStringArray()
		var scheduled: Dictionary = {}
		var plan_lines:=PackedStringArray()
		if day>=today:
			scheduled = Planner.clean_plan(ui.planner_drafts[str(day)]) if licensed and ui.planner_drafts.has(str(day)) else Planner.plan(ui.career,day)
			var training_count: int = scheduled["training"].size()
			var match_count := int(scheduled["matches"])
			if training_count>0 or match_count>0:
				plan_lines.append("Трен. %d · FACEIT %d"%[training_count,match_count])
			if int(scheduled.get("dm_minutes",0))>0 or int(scheduled.get("aim_duels",0))>0:
				plan_lines.append("DM %d мин · AIM %d"%[int(scheduled.get("dm_minutes",0)),int(scheduled.get("aim_duels",0))])
		if AmateurCircuit.player_reserve(ui.career,day)>0:
			var cup:=AmateurCircuit.current(ui.career)
			events.append("18:00 · "+str(cup.name)+(" · Финал" if int(cup.round)==1 else " · Полуфинал"))
		elif day>today and not ps.amateur.is_empty():
			var entry:=AmateurCircuit.Ballot.decision(ui.career,day)
			if entry.get("status","") in ["ENTER","VOTE"]:
				events.append("18:00 · "+str(AmateurCircuit.Format.edition(day).name)+(" · Заявка" if entry.status=="ENTER" else " · Голосование"))
		if day > 1 and Attributes.is_birthday(development, day):
			events.append(ui._t("BIRTHDAY"))
		var scheduled_cups := Tournaments.calendar_entries(ui.career,day)
		for index in range(scheduled_cups.size()-1,-1,-1):
			events.insert(0,scheduled_cups[index])
		if day>=int(ui.career["day"]) and not Tournaments.Activity.regular_fixture(ui.career,day).is_empty():
			events.insert(0,"18:00 "+("Матч клуба"))
		if not ps["contract"].is_empty() and day == int(ps["contract"]["end"]):
			events.append(ui._t("CONTRACT END"))
		var trial: Dictionary=ps["trial"]
		if not trial.is_empty() and not bool(trial.get("offer",false)):
			var last:=int(trial.get("expires",0))-1
			if day>=today and day<=last and (day==today or day==last):
				var club:=GameData.club_display_name(str(trial.get("tag","")))
				var window:="Последний день" if day==last else "до %s включительно"%Calendar.date_text(last)
				events.append("Просмотр: %s · %d/3 · %s"%[club,int(trial.get("games",0)),window])
		for invite in ps["invitations"]:
			if day==int(invite["expires"])-1:
				events.append("Последний день ответа на приглашение")
				break
		if day % FaceitRules.SEASON_DAYS == 0:
			events.append(ui._t("SEASON END"))
		var count := int(activity_counts.get(day,0))
		if count > 0:
			events.append("Записей: %d"%count)
		if events.is_empty() and plan_lines.is_empty():
			events.append(("Свободно") if day>=today else "—")
		# Keep event kinds separate from their localized captions. The day tile
		# shows one compact plan line, the sidebar keeps every activity.
		var extras:=events.duplicate()
		events=plan_lines+extras
		var focus_names:=PackedStringArray()
		var map_name:=""
		var weapon:=""
		var estimate := ""
		if not scheduled.is_empty():
			estimate = PlannerUI.workload(ui,scheduled)
			for focus in scheduled["training"]:
				focus_names.append(CalendarUI.caption(ui._t(str(focus))))
			if int(scheduled["matches"])>0:
				map_name=CalendarUI.caption(ui._t(str(scheduled["map"])))
			if int(scheduled["dm_minutes"])>0:
				weapon=str(scheduled["dm_weapon"])
		var date:=Calendar.Dates.date(day)
		var month:=str(PlannerUI.MONTHS[int(date.month)-1])
		rows.append({"day":day,"number":int(Calendar.Dates.date(day)["day"]),"weekday":Calendar.Dates.weekday(day),"short":Calendar.weekday_text(day,ui.ui_language),"date":"%d %s"%[int(date.day),month],
			"weekday_title":PlannerUI.DAYS[Calendar.Dates.weekday(day)],"events":events,"details":extras,
			"focus_names":focus_names,"map_name":map_name,"weapon":weapon,
			"matches":int(scheduled.get("matches",0)),"training":scheduled.get("training",[]).size(),"dm":int(scheduled.get("dm_minutes",0)),"aim":int(scheduled.get("aim_duels",0)),"workload":estimate,"can_edit":licensed,"draft":licensed and day>=today and ui.planner_drafts.has(str(day))})
	var preview_day:=int(ui.get_meta("calendar_mail_preview",ui.planner_day))
	if ui.has_meta("calendar_mail_preview"): ui.remove_meta("calendar_mail_preview")
	var view := {"title":Calendar.Dates.month_title(today,ui.ui_language),"ru":ui.ui_language=="ru","today":today,
		"preview_day":preview_day,"rows":rows,"busy":ui.match_busy or ui.activity_busy or ui.planner_running,"width":CyberDesign.width(ui)}
	if defer_controls:
		week_page.set_meta("calendar_month_view_seed",view)
		if not ui._morning_ui_trace.is_empty():
			ui._morning_ui_trace["deferred_month_mounts"]=int(ui._morning_ui_trace["deferred_month_mounts"])+1
	else:
		ui._mount_calendar_month_view(week_page,view)
