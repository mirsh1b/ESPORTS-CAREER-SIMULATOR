extends Node

const CareerModal = preload("res://scripts/career_modal.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Aim = preload("res://scripts/aim_hub.gd")
const Views = preload("res://scripts/career_ui/views.gd")

var ui: Control


func _init(scene: Control) -> void:
	ui = scene


# Opening this dialog never releases a seat. The confirmed callback
# rechecks that exact event, refunds it once and retries normal admission.
func booking_prompt(duration: int,retry: Callable) -> bool:
	var warning:=Aim.booking_reason(ui.career,duration)
	if warning.is_empty(): return false
	if is_instance_valid(ui.get_node_or_null("AimBookingConflict")): return true
	ui.clock_running=false
	ui.clock_accumulator=0.0
	for reg in ui.career.get("aim_hub",{}).get("daily_cups",[]):
		if reg.get("status","")!="OPEN" or not "you" in reg.get("roster",[]): continue
		var id:=str(reg["id"])
		var dialog:=CareerModal.new()
		dialog.fit_content=true
		dialog.name="AimBookingConflict"
		dialog.eyebrow_text="AIM HUB / КУБКИ"
		dialog.heading_text="Снять заявку на кубок?"
		dialog.message_text="Старт в %s. Если продолжишь, можешь пропустить жеребьёвку. До старта можно отменить заявку и вернуть взнос."%Calendar.clock_text(posmod(int(reg["close"]),1440))
		dialog.accept_text="Снять заявку и продолжить"
		dialog.cancel_text="Оставить заявку"
		dialog.destructive=true
		dialog.confirmed.connect(func():
			dialog.queue_free()
			if ui.match_busy or ui.activity_busy or ui.planner_running or ui.closing_career or ui.close_requested: return
			if not Aim.leave_cup(ui.career,id): return
			ui._save_faceit_social()
			retry.call_deferred())
		dialog.canceled.connect(dialog.queue_free)
		ui.add_child(dialog)
		dialog.popup_centered()
		return true
	CareerModal.notice(ui,"Кубок AIM",warning)
	return true


func pick_cup(id: String) -> void:
	if ui.match_busy or ui.activity_busy or Aim.sync_cups(ui.career,id).is_empty():
		return
	ui.aim_cup_id = id
	if not Views.AimUI.refresh_cups(ui): ui._show_page("AIM")


func enter_cup() -> void:
	if ui.clock_step_active:
		if not await ui.clock_idle.await_idle_clock_boundary(): return
	if ui.match_busy or ui.activity_busy:
		return
	var registration := Aim.sync_cups(ui.career,ui.aim_cup_id)
	if not registration.is_empty() and Aim.enter_cup(ui.career,str(registration["mode"]),randi(),str(registration["id"])):
		ui.aim_notice = ""
		ui._save_faceit_social()
	else:
		ui._show_page("AIM")


func leave_cup() -> void:
	if ui.clock_step_active:
		if not await ui.clock_idle.await_idle_clock_boundary(): return
	if ui.match_busy or ui.activity_busy:
		return
	if Aim.leave_cup(ui.career,ui.aim_cup_id):
		ui._save_faceit_social()
