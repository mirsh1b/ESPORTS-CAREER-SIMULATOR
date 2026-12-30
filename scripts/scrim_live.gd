extends RefCounted

const K=preload("res://scripts/open_circuit_stats/kit.gd")
const U=preload("res://scripts/scrim_design.gd")
const Live=preload("res://scripts/pro_live_match_ui.gd")

signal dismissed
var session: Dictionary
var phase:="PRE-MATCH"
var fast:=false
var leaving:=false
var stage: VBoxContainer
var title: Label
var skip: Button
var layout_width:=0

func play(ui: Control,command) -> void:
	session=command.session
	var busy: bool=ui.activity_busy
	var activity: String=ui.activity_name
	ui.activity_busy=true
	ui.activity_name="TEAM SCRIM"
	if ui.faceit_workspace:
		ui.browser_shell.remember_faceit_view()
		ui.faceit_workspace=false
		ui.room_open=false
	ui.scrim_live=self
	ui._show_page("SCRIMS")
	ui.page_scroll.scroll_vertical=0
	ui.page_scroll.scroll_horizontal=0
	await ui.get_tree().create_timer(0.45).timeout
	while not command.finished():
		command.play_round()
		if fast: continue
		phase="LIVE · ROUND %d"%command.completed_rounds()
		_draw_board(ui)
		await ui.get_tree().create_timer(0.52*maxf(0.1,ui.match_pacing_scale)).timeout
	if not leaving:
		phase="FINAL"
		title.text="Итог прака"
		skip.hide()
		_draw_board(ui)
		ui.page_scroll.scroll_vertical=0
		await dismissed
	ui.scrim_live=null
	ui.activity_busy=busy
	ui.activity_name=activity

func _leave() -> void:
	if leaving: return
	leaving=true
	fast=true
	dismissed.emit()

func build(ui: Control) -> void:
	ui.shell_topbar.hide()
	var panel:=K.panel(ui.fixed_page_bar,U.DARK)
	var bar:=K.row(K.margin(panel,18,8),16)
	K.icon(bar,"team",28,U.MINT)
	K.txt(bar,"ПРАКИ",U.readable(bar,20),U.MINT,true)
	K.icon(bar,"next",16,U.DIM)
	title=K.txt(bar,"Итог прака" if phase=="FINAL" else "Командный прак",U.readable(bar,20),U.INK,true,true)
	var px:=U.readable(bar,17)
	skip=K.btn(bar,"К результату","Доиграть оставшиеся раунды и показать итог",func():fast=true,"ScrimSkip",U.INK,U.TILE,px,230)
	skip.visible=phase!="FINAL"
	var back:=K.btn(bar,"К расписанию   Esc","Вернуться к расписанию. Оставшиеся раунды будут рассчитаны автоматически.",_leave,"ScrimBack",U.MINT,U.ACTIVE,px,300)
	var escape:=InputEventKey.new()
	escape.keycode=KEY_ESCAPE
	back.shortcut=Shortcut.new()
	back.shortcut.events=[escape]
	stage=K.column(ui.page_container,0)
	stage.name="ScrimLive"
	stage.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_draw_board(ui)
	stage.resized.connect(_resize_board.bind(ui),CONNECT_DEFERRED)

func _resize_board(ui: Control) -> void:
	if ui.scrim_live==self and is_instance_valid(stage) and int(stage.size.x)!=layout_width:
		_draw_board(ui)

func _draw_board(ui: Control) -> void:
	layout_width=int(stage.size.x)
	Live.refresh(ui,stage,session,phase)
	# Preserve small captions at 720p without scaling the entire scoreboard.
	var minimum:=U.floor_size(stage,15,11)
	for label: Label in stage.find_children("*","Label",true,false):
		if label.get_theme_font_size("font_size")<minimum:
			label.add_theme_font_size_override("font_size",minimum)
