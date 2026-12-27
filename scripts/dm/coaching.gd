extends RefCounted

const DMProgress = preload("res://scripts/dm_progress.gd")
const ContractData = preload("res://scripts/career_contract_data.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Planner = preload("res://scripts/career_planner.gd")
const DM = preload("res://scripts/cybershoke.gd")
const Views = preload("res://scripts/career_ui/views.gd")

var ui: Control


func _init(scene: Control) -> void:
	ui = scene


func is_idle() -> bool:
	return ui.active_page=="CYBERSHOKE" and ui.dm_tab=="COACH" and not ui.career.is_empty() and not ui.activity_busy and not ui.match_busy and not ui.planner_running and not ui.dm_waiting


func refresh_coach() -> void:
	if not is_idle(): return
	if ui.page_container.get_meta("dm_coach_revision",[])==Views.DMUI.coach_revision(ui.career): return
	if bool(ui.page_container.get_meta("dm_coach_rendered",false)) and not Planner.has_coach(ui.career):
		ui.dm_notice="Лицензия закончилась. Планы сохранены, авторежим остановлен."
	var scroll: int = ui.page_scroll.scroll_vertical if is_instance_valid(ui.page_scroll) else 0
	ui._show_page("CYBERSHOKE")
	if is_instance_valid(ui.page_scroll): ui.page_scroll.set_deferred("scroll_vertical",scroll)


func coach_buy(plan: int = 1,shown_cost: int = -1,shown_tier: int = -1) -> void:
	if not is_idle(): return
	var coach := preload("res://scripts/dm_career.gd")
	var wallet := ContractData.state(ui.career)
	var now := DM.stamp(ui.career)
	var cost: int=coach.quote(wallet,now,plan)
	# Expiry between rendering and a click must not turn a discounted
	# upgrade into a full-price purchase. No charge on a stale offer.
	if shown_cost>=0 and (cost!=shown_cost or coach.tier(wallet,now)!=shown_tier):
		ui.dm_notice="Условия изменились. Проверь цену ещё раз. Деньги не списаны."
	elif not SaveManager.stage_career(ui.career):
		# stage_career validates the live career without writing a snapshot.
		ui.dm_notice="Не удалось проверить сохранение. Деньги не списаны."
	elif coach.buy(wallet,now,0,plan):
		ui.dm_notice="%s активирован · списано $%d"%[coach.PLAN_NAMES[plan],cost]
	else:
		ui.dm_notice="Недостаточно средств или тариф недоступен"
	ui._show_page("CYBERSHOKE")


func current_drill() -> Dictionary:
	if not is_idle() or not Planner.has_coach(ui.career): return {}
	var drill := Planner.Coach.player_report(ui.career,DM.state(ui.career),DM.stamp(ui.career),DM.WEAPONS)
	if drill.is_empty() or drill["reason"]=="INSUFFICIENT": return {}
	if drill["weapon"] not in DM.WEAPONS or drill["style"] not in DM.styles(str(drill["weapon"])): return {}
	if int(drill["duration"])<=0 or int(drill["duration"]) not in DMProgress.DURATIONS: return {}
	return drill


func coach_prepare() -> void:
	var drill := current_drill()
	if drill.is_empty(): return
	ui.dm_weapon = str(drill["weapon"])
	ui.dm_style = str(drill["style"])
	ui.set_meta("dm_target_minutes",int(drill["duration"]))
	ui._dm_tab("SERVERS")


func coach_draft(displayed_day: int) -> void:
	var drill := current_drill()
	if drill.is_empty() or int(ui.career["day"])!=displayed_day or ui.planner_drafts.has(str(displayed_day)): return
	var draft := Planner.with_coach_dm(Planner.plan(ui.career,displayed_day),drill,int(drill["duration"]))
	ui._remember_planner_draft(displayed_day,draft)
	ui._select_planner_day(displayed_day)


# Called only from the explicit ELITE confirmation dialog. Check every
# date before writing any; never discard an editor draft or launch the clock.
func coach_week(first: int,shown: Array,weapon: String,style: String) -> void:
	var drill := current_drill()
	if drill.is_empty() or Planner.coach_tier(ui.career)!=3: return
	var week: Array=drill["programme"]
	if first!=int(ui.career["day"]) or shown!=week or week.size()!=7 or weapon!=drill["weapon"] or style!=drill["style"]:
		ui.dm_notice="Рекомендации изменились. Проверь план ещё раз."
		ui._show_page("CYBERSHOKE")
		return
	var updates: Array[Dictionary]=[]
	for index in range(7):
		var day := first+index
		if ui.planner_drafts.has(str(day)):
			ui.dm_notice="Сначала сохрани или сбрось черновик за "+Calendar.date_text(day)+"."
			ui._show_page("CYBERSHOKE")
			return
		updates.append(Planner.with_coach_dm(Planner.plan(ui.career,day),drill,int(week[index])))
	if not SaveManager.stage_career(ui.career):
		ui.dm_notice="Не удалось проверить сохранение. План не изменён."
		ui._show_page("CYBERSHOKE")
		return
	ui._pause_clock(false)
	for index in range(7):
		Planner.set_plan(ui.career,first+index,updates[index],false)
	ui._select_planner_day(first)
