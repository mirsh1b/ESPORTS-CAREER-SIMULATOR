extends SceneTree
## Compare the shared-width traversal against a fresh second measurement.
## This is a small typography unit gate, not a game or performance run.
const Layout = preload("res://scripts/interface_ui.gd")
const Typography = preload("res://scripts/ui_text_readability.gd")
const Pager = preload("res://scripts/virtual_history_page.gd")
const CAPTIONS := ["", "08:00", "..........  .......... ..............",
	"Тренировки и матчи в расписании", "История карьеры\nРазмер и перенос строк",
	"FACEIT · очередь и матч", "التوقيت · 08:00 · 北京", "Қарапайым күнтізбе"]
var checks := 0
var shared := 0
var rendered: Array[Vector2i] = []


func _initialize() -> void:
	call_deferred("_run")


func _new_label(parent: Control, caption: String, style: int, px: int) -> Label:
	var label := Label.new()
	label.text=caption
	label.autowrap_mode=TextServer.AUTOWRAP_OFF if style==1 else TextServer.AUTOWRAP_WORD_SMART
	label.clip_text=style==2
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS if style==3 else TextServer.OVERRUN_NO_TRIMMING
	label.max_lines_visible=1 if style==4 else -1
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.custom_minimum_size=Vector2(7.0*style,12.0)
	if px>0: label.add_theme_font_size_override("font_size",px)
	parent.add_child(label)
	return label


func _reading(label: Label) -> Array:
	return [label.text,label.custom_minimum_size,label.autowrap_mode,label.max_lines_visible,
		label.clip_text,label.text_overrun_behavior,label.tooltip_text,label.mouse_filter,
		label.get_theme_font_size("font_size"),label.get_theme_constant("line_spacing")]


func _compare(want: Label, got: Label, where: String) -> bool:
	var measured := Typography.polish(want)
	if measured>=0.0:
		shared+=1
		if measured!=Layout.widest_line(want.text,want.get_theme_font("font"),want.get_theme_font_size("font_size")):
			printerr("FAIL: reused native width differs from fresh shaping ",where)
			return false
	Layout.readable_label(want)
	Layout.stabilize_layout(got)
	checks+=1
	if _reading(want)!=_reading(got):
		printerr("FAIL: layout changed ",where," want ",_reading(want)," got ",_reading(got))
		return false
	return true


func _rows(container: VBoxContainer, first: int, last: int) -> void:
	rendered.append(Vector2i(first,last))
	for row in range(first,last):
		var label := Label.new()
		label.text=str(row)
		container.add_child(label)


func _restored_page() -> bool:
	var pager := Pager.new()
	root.add_child(pager)
	pager.setup(35,8,_rows,999)
	var ok: bool = rendered==[Vector2i(32,35)] and pager.page==4 and pager.next.disabled and not pager.previous.disabled
	ok=ok and pager.body.get_child_count()==3 and (pager.body.get_child(0) as Label).text=="32"
	pager.previous.pressed.emit()
	ok=ok and rendered==[Vector2i(32,35),Vector2i(24,32)] and pager.page==3
	pager.free()
	return ok


func _run() -> void:
	var screen := Control.new()
	root.add_child(screen)
	for vertical in [true,false]:
		var parent: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
		screen.add_child(parent)
		for px in [0,17,34]:
			for caption in CAPTIONS:
				for style in range(5):
					var want := _new_label(parent,caption,style,px)
					var got := _new_label(parent,caption,style,px)
					var where := "%s %s %s %s"%[vertical,px,style,caption]
					if not _compare(want,got,where):
						screen.free()
						quit(1)
						return
					# Recompute for a changed label with the same object and parent.
					for label in [want,got]:
						label.text="Следующий день\n"+caption
						label.add_theme_font_size_override("font_size",40)
					if not _compare(want,got,where+" updated"):
						screen.free()
						quit(1)
						return
					want.free()
					got.free()
	screen.free()
	if checks!=480 or shared<40:
		printerr("FAIL: not enough width reuse exercised; cases=",checks," shared=",shared)
		quit(1)
		return
	if not _restored_page():
		printerr("FAIL: invalid saved history page should clamp once, without an initial page-zero render")
		quit(1)
		return
	print("PASS: ",checks," equivalent layouts and ",shared," measurably reused native widths")
	print("PASS: restored history page rendered only its final range; Previous works")
	quit()
