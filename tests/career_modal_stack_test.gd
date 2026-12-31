extends SceneTree
## Focused real Godot native controls. No game world, clock, saves, rendering
## or external CI; two ordinary CareerModals plus the real OS ExitDialog.
const Modal = preload("res://scripts/career_modal.gd")
const ExitModal = preload("res://scripts/exit_dialog.gd")
var host: Control
var failures: Array[String]=[]
var checks:=0
var events: Array[String]=[]

func _initialize() -> void: call_deferred("_run")
func check(ok: bool,msg: String) -> void:
	checks+=1
	if not ok: failures.append(msg);printerr("MODAL_STACK FAIL: ",msg)
func settle() -> void:
	for i in range(4): await process_frame
func focus_is(b: Control) -> bool: return root.gui_get_focus_owner()==b
func modal(name_: String):
	var m:=Modal.new();m.name=name_;m.heading_text=name_;m.message_text="Тестовая панель"
	m.confirmed.connect(func():events.append(name_+":confirm"));m.canceled.connect(func():events.append(name_+":cancel"))
	host.add_child(m);m.popup_centered();return m
func key(code: Key,shift: bool=false) -> void:
	var event:=InputEventKey.new();event.keycode=code;event.pressed=true;event.shift_pressed=shift
	root.push_input(event)
	var release:=InputEventKey.new();release.keycode=code;release.pressed=false;release.shift_pressed=shift;root.push_input(release)
	await settle()
func button(modal_: Node,name_: String) -> Button: return modal_.find_child(name_,true,false) as Button

func _run() -> void:
	root.size=Vector2i(1280,720);host=Control.new();root.add_child(host);host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background:=Button.new();background.text="Фон";host.add_child(background);background.size=Vector2(180,45);background.grab_focus();await settle()
	var lower=modal("LowerDecision");await settle()
	var lower_safe:=button(lower,"ModalCancel");var lower_ok:=button(lower,"ModalConfirm")
	check(lower.is_processing_input() and focus_is(lower_safe),"first real modal owns focus and input")
	lower_ok.grab_focus()
	var upper=modal("UpperDecision");await settle()
	var upper_safe:=button(upper,"ModalCancel");var upper_ok:=button(upper,"ModalConfirm")
	check(lower.visible and upper.visible and upper.layer>lower.layer and not lower.is_processing_input() and upper.is_processing_input(),"two visible dialogs: only top accepts input")
	check(focus_is(upper_safe) and events.is_empty(),"showing upper never resolves lower and only upper owns focus")
	await key(KEY_TAB);check(focus_is(upper_ok),"Tab stays in upper modal")
	await key(KEY_TAB,true);check(focus_is(upper_safe),"Shift+Tab stays in upper modal")
	lower_safe.grab_focus();await settle();check(focus_is(upper_safe),"background modal cannot steal focus back")
	await key(KEY_ESCAPE);check(not upper.visible and lower.visible and events==["UpperDecision:cancel"],"Escape resolves only upper modal")
	check(lower.is_processing_input() and focus_is(lower_ok),"exact previous focused button resumes in lower modal")
	# OS-close dialog is the actual subclass the career session constructs.
	var exit_dialog:=ExitModal.new();exit_dialog.name="ExitDialog";exit_dialog.stay_requested.connect(func():events.append("exit:stay"));host.add_child(exit_dialog)
	exit_dialog.popup_centered();await settle()
	var stay:=button(exit_dialog,"ExitStay");var wait:=button(exit_dialog,"ExitWait")
	check(exit_dialog.is_processing_input() and focus_is(stay),"actual exit dialog owns input and safe focus")
	var notice=modal("LaterNotice");await settle()
	check(notice.visible and not notice.is_processing_input() and exit_dialog.layer>notice.layer and exit_dialog.is_processing_input(),"later ordinary modal cannot cover or steal OS exit")
	check(focus_is(stay),"exit focus preserved despite later notice")
	await key(KEY_TAB);check(focus_is(wait),"Tab stays in actual exit dialog")
	await key(KEY_ESCAPE);check(not exit_dialog.visible and notice.visible and lower.visible and events==["UpperDecision:cancel","exit:stay"],"Escape cancels only exit; pending choices retained")
	check(notice.is_processing_input() and focus_is(button(notice,"ModalCancel")),"next still-visible notice resumes")
	notice.queue_free();await settle()
	check(lower.visible and lower.is_processing_input() and focus_is(lower_safe),"direct freeing visible top restores lower ownership")
	await key(KEY_ESCAPE);check(not lower.visible and events==["UpperDecision:cancel","exit:stay","LowerDecision:cancel"],"last pending lower decision remains deliberate")
	check(focus_is(background),"closing final modal restores original background focus")
	Modal.notice(host,"Проверка","Короткое сообщение")
	await settle()
	var brief:=host.get_node("CareerNotice") as Modal
	var brief_height:=brief._panel.size.y
	check(brief_height<320 and not brief._body.get_parent().get_v_scroll_bar().visible,"short notice fits without a scrollbar")
	check(focus_is(button(brief,"ModalConfirm")) and not brief._eyebrow.text.contains("ПОДТВЕРЖДЕНИЕ"),"notice owns one acknowledgement")
	await key(KEY_ESCAPE)
	Modal.notice(host,"Проверка","Очень длинное сообщение. ".repeat(120),true)
	await settle()
	var warning:=host.get_node("CareerNotice") as Modal
	check(warning._panel.size.y>brief_height and warning._body.get_parent().get_v_scroll_bar().visible,"long notice keeps text scrollable")
	check(warning._panel.get_global_rect().encloses(button(warning,"ModalConfirm").get_global_rect()),"long notice keeps action inside panel")
	await key(KEY_ESCAPE)
	check(focus_is(background),"closing notices restores focus")
	print("CAREER_MODAL_STACK assertions=",checks," failures=",failures.size()," signals=",events)
	if failures.is_empty():print("CAREER_MODAL_STACK PASS")
	else:printerr(failures)
	host.queue_free();await settle();quit(0 if failures.is_empty() else 1)
