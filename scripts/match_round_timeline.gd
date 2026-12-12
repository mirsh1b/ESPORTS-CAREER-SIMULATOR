extends GridContainer

# One focusable column for both teams. The outer labels are deliberately
# outside the horizontal scroll so a long overtime never hides either team.
const Rules = preload("res://scripts/match_score_rules.gd")
const Room = preload("res://scripts/matchroom_layout.gd")
const Broadcast = preload("res://scripts/matchroom_broadcast.gd")
const UI = preload("res://scripts/interface_ui.gd")
const Mark = preload("res://scripts/match_round_outcome.gd")
const Column = preload("res://scripts/match_round_column.gd")
const FONT = preload("res://assets/career_home/inter/Inter_400Regular.ttf")
const BOLD = preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const INK := Color("#f3f3f3")
const SOFT := Color("#b8b8b8")

class KeyGlyph extends Control:
	var reason: String
	func _draw() -> void:
		Mark.draw(self,reason,size*0.5,19,Color("#d1d1d1"),Color("#202020"))

var _half: int
var _teams: Array[String]
var _scores: Array[Label]
var _phase: Label
var _scroll: ScrollContainer
var _drawer: Control
var _journal: TextEdit
var _detail: Label
var _follow: Button
var _picker: OptionButton
var _unknown: HBoxContainer
var _lines: Array[int]
var _pinned := -1
var _active := -1

func mount(ui, box: VBoxContainer, version: int) -> void:
	name = "MatchRoundTimeline"
	_half = Rules.half(version)
	_teams = [ui._match_team_name(0),ui._match_team_name(1)]
	var body := _row(box,0)
	_mount_teams(ui,body,version)
	_scroll = ScrollContainer.new()
	_scroll.name = "RoundHistoryScroll"
	_scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	body.add_child(_scroll)
	add_theme_constant_override("h_separation",0)
	add_theme_constant_override("v_separation",0)
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_SHRINK_BEGIN
	_scroll.add_child(self)
	_resize_history(_half*2)
	visibility_changed.connect(_reveal_latest)
	resized.connect(_reveal_latest)
	_mount_legend(box)

func _mount_teams(ui, body: HBoxContainer, version: int) -> void:
	var teams := VBoxContainer.new()
	teams.add_theme_constant_override("separation",0)
	teams.size_flags_vertical = SIZE_SHRINK_BEGIN
	teams.custom_minimum_size.x = 280
	body.add_child(teams)
	body.resized.connect(func():
		teams.custom_minimum_size.x = clampf(body.size.x*0.18,226,300)
	)
	var header := _row(teams,0)
	header.custom_minimum_size.y = Column.AXIS
	_label(header,"  Раунды   ",15,INK,true)
	_label(header,Rules.label(version),15,SOFT,true).size_flags_horizontal = SIZE_EXPAND_FILL
	_label(header,"СЧЁТ   ",14,SOFT,true)
	var lobby: Dictionary = ui.room_result.get("lobby",{})
	for i in range(2):
		var tile := PanelContainer.new()
		tile.custom_minimum_size.y = Column.ROW
		var skin := StyleBoxFlat.new()
		skin.bg_color = Color("#282828")
		skin.border_color = Column.SEAM
		skin.border_width_top = 1
		skin.border_width_right = 1
		if i==1: skin.border_width_bottom = 1
		skin.content_margin_left = 10
		skin.content_margin_right = 10
		tile.add_theme_stylebox_override("panel",skin)
		teams.add_child(tile)
		var row := _row(tile,10)
		var captain := Room.highest_elo_player(lobby.get("ours" if i==0 else "theirs",[]))
		if not captain.is_empty():
			var portrait := Room.avatar(ui,captain,Vector2(22,22))
			portrait.size_flags_vertical = SIZE_SHRINK_CENTER
			row.add_child(portrait)
		var team := _label(row,_teams[i],16,INK,true)
		team.size_flags_horizontal = SIZE_EXPAND_FILL
		_clip(team)
		var score := _label(row,"0",18,INK,true)
		score.custom_minimum_size.x = 40
		score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_scores.append(score)

func _mount_legend(box: VBoxContainer) -> void:
	var footer := _row(box,14)
	var keys := HFlowContainer.new()
	keys.size_flags_horizontal = SIZE_EXPAND_FILL
	keys.add_theme_constant_override("h_separation",24)
	keys.add_theme_constant_override("v_separation",5)
	footer.add_child(keys)
	_phase = _label(footer,"",15,Column.ORANGE,true)
	_phase.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_phase.custom_minimum_size.x = 280
	_clip(_phase)
	for pair in [["T","Атака",Broadcast.HOME],["CT","Защита",Broadcast.AWAY]]:
		var row := _row(keys,6)
		_label(row,pair[0],15,pair[2],true)
		_label(row,pair[1],15,SOFT)
	for kind in Mark.CAPTIONS.keys()+[""]:
		var row := _row(keys,6)
		var icon := KeyGlyph.new()
		icon.reason = kind
		icon.custom_minimum_size = Vector2(22,20)
		row.add_child(icon)
		_label(row,Mark.CAPTIONS.get(kind,"Нет данных о причине"),15,SOFT)
		if kind=="":
			_unknown = row
			_unknown.hide()

func attach_journal(box: VBoxContainer, drawer: Control) -> TextEdit:
	_drawer = drawer
	var bar := _row(box,18)
	_label(bar,"События матча",21,INK,true)
	_detail = _label(bar,"",17,INK,true)
	_detail.size_flags_horizontal = SIZE_EXPAND_FILL
	_clip(_detail)
	_picker = OptionButton.new()
	_picker.name = "RoundEventPicker"
	_picker.accessibility_name = "Перейти к событиям раунда"
	_picker.tooltip_text = "Выбери сыгранный раунд или нажми на его номер во вкладке «Счёт»"
	_picker.add_item("Выбрать раунд")
	_picker.set_item_disabled(0,true)
	_picker.disabled = true
	_picker.get_popup().max_size = Vector2i(0,360)
	_picker.item_selected.connect(func(item: int): select_round(item-1))
	bar.add_child(_picker)
	_follow = Button.new()
	_follow.text = "К последнему раунду"
	_follow.tooltip_text = "Снова показывать новые события"
	_follow.visible = false
	_follow.pressed.connect(select_round.bind(-1))
	bar.add_child(_follow)
	var close := Button.new()
	close.name = "RoundEventClose"
	close.text = "Свернуть"
	close.tooltip_text = "Свернуть журнал раундов"
	close.pressed.connect(_close_journal)
	bar.add_child(close)
	_journal = TextEdit.new()
	_journal.name = "RoundEventLog"
	_journal.editable = false
	_journal.scroll_smooth = false
	_journal.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_journal.custom_minimum_size.y = 154
	_journal.add_theme_font_override("font",FONT)
	_journal.add_theme_font_size_override("font_size",17)
	_journal.add_theme_constant_override("line_spacing",5)
	_journal.add_theme_stylebox_override("read_only",Broadcast.skin(Color("#101010"),SOFT,12))
	_journal.add_theme_color_override("font_readonly_color",Color("#dddddd"))
	_journal.accessibility_name = "События матча по раундам"
	box.add_child(_journal)
	# TextEdit recalculates its range after wrapping the appended block.
	# Following before that point alone would leave the last events clipped.
	_journal.get_v_scroll_bar().changed.connect(_follow_range,CONNECT_DEFERRED)
	_journal.visibility_changed.connect(_restore_log)
	return _journal

func _follow_range() -> void:
	if _pinned<0:
		_journal.scroll_vertical = _journal.get_v_scroll_bar().max_value

func _resize_history(total: int) -> void:
	while get_child_count()>total:
		var child := get_child(-1)
		remove_child(child)
		child.queue_free()
	columns = total
	while get_child_count()<total:
		var i := get_child_count()
		var cell := Column.new()
		cell.setup(i,_half)
		cell.pressed.connect(_open_round.bind(i))
		add_child(cell)

# Called by the existing scoreboard notifications. Only newly confirmed
# rounds are decoded. Old columns, selection and log scroll survive an update.
func refresh(result: Dictionary, completed: int, live: bool, stage: String) -> void:
	var rounds: Array = result.get("rounds",[])
	var n := clampi(completed,0,rounds.size())
	var next := n if live else -1
	var regulation := _half*2
	var total := regulation+6*ceili(float(maxi(0,n+int(live)-regulation))/6.0)
	if n<_lines.size():
		_pinned = -1
		_active = -1
		_lines.clear()
		_drawer.hide()
		_journal.clear()
		while _picker.item_count>1: _picker.remove_item(_picker.item_count-1)
		_picker.select(0)
		_picker.disabled = true
		_follow.hide()
		_unknown.hide()
		for col: Column in get_children():
			col.pinned = false
			col.set_pending(false)
	if total!=columns: _resize_history(total)
	if _active!=next and _active>=n and _active<total:
		(get_child(_active) as Column).set_pending(false)
	var changed := n!=_lines.size() or next!=_active
	for i in range(_lines.size(),n):
		var entry: Dictionary = rounds[i] if rounds[i] is Dictionary else {}
		_append(i,entry)
	if next>=0:
		var cell := get_child(next) as Column
		if next!=_active or cell.upcoming!=(stage!="LIVE"):
			cell.set_pending(true,stage!="LIVE")
	_active = next
	var last: Dictionary = rounds[n-1] if n>0 and rounds[n-1] is Dictionary else {}
	_scores[0].text = str(last.get("our_score",result.get("our_score",0)))
	_scores[1].text = str(last.get("enemy_score",result.get("enemy_score",0)))
	var phase := "Первая половина" if n<_half else "Вторая половина"
	if n>=regulation: phase = "Овертайм %d"%(1+floori(float(n-regulation)/6))
	if n==0:
		_journal.placeholder_text = "Ждём начала первого раунда" if live else "Подробные события этого матча не сохранились"
	if not live:
		_phase.text = "Матч завершён"
	elif stage.begins_with("WARMUP"):
		_phase.text = "Разминка"
	elif stage.begins_with("HALFTIME") or stage.begins_with("OVERTIME"):
		_phase.text = "Смена сторон   /   Раунд %d"%(n+1)
	else:
		_phase.text = "%s   /   Раунд %d"%[phase,n+1]
	_phase.tooltip_text = _phase.text
	if changed and _pinned<0:
		_focus_log()
		_reveal_latest()

func _append(index: int, entry: Dictionary) -> void:
	var point := Mark.read(entry)
	if not Mark.CAPTIONS.has(point.reason): _unknown.show()
	var winner := "Победитель не указан" if point.team<0 else _teams[point.team]
	if not str(point.side).is_empty(): winner += " (%s)"%point.side
	var score := "%s:%s"%[entry.get("our_score","—"),entry.get("enemy_score","—")]
	var summary := "Раунд %d  ·  %s  ·  %s  ·  %s"%[index+1,winner,point.caption,score]
	(get_child(index) as Column).record(point,summary)
	var note := UI.event_text(str(entry.get("note","")))
	var block := PackedStringArray(["R%02d   ·   Наша сторона: %s   ·   %s   ·   %s"%[index+1,entry.get("side","—"),score,point.caption if note.is_empty() else note]])
	for event in entry.get("events",[]):
		if event is Dictionary and event.has("text"):
			block.append("     "+UI.event_text(str(event.text)))
	# Keep the original empty line as an append anchor. TextEdit accepts
	# insertion only at an existing line, including this trailing blank.
	var line := _journal.get_line_count()-1
	_lines.append(line)
	_picker.add_item("Раунд %d   ·   %s"%[index+1,score])
	_picker.disabled = false
	var scroll := _journal.scroll_vertical
	_journal.insert_line_at(line,"\n".join(block))
	if _pinned>=0: _journal.scroll_vertical = scroll

func _open_round(index: int) -> void:
	if index<0 or index>=_lines.size(): return
	if _drawer.visible and _pinned==index:
		_close_journal()
		return
	select_round(index)
	_drawer.show()

func _close_journal() -> void:
	var index := _pinned if _pinned>=0 else _lines.size()-1
	_drawer.hide()
	select_round(-1)
	if index>=0 and index<get_child_count():
		(get_child(index) as Column).grab_focus()

func select_round(index: int) -> void:
	if index < -1 or index>=_lines.size(): return
	if _pinned>=0:
		var old := get_child(_pinned) as Column
		old.pinned = false
		old.queue_redraw()
	_pinned = index
	_picker.select(index+1)
	if _pinned>=0:
		var cell := get_child(_pinned) as Column
		cell.pinned = true
		cell.queue_redraw()
	_follow.visible = _pinned>=0
	_focus_log()
	_reveal_latest()

func _focus_log() -> void:
	if _lines.is_empty():
		_detail.text = ""
		return
	var index := _pinned if _pinned>=0 else _lines.size()-1
	var cell := get_child(index) as Column
	_detail.text = cell.summary
	_detail.tooltip_text = cell.summary
	_detail.add_theme_color_override("font_color",cell.result.tint)
	var line := _lines[index] if _pinned>=0 else _journal.get_line_count()-1
	_journal.set_caret_line(line)
	if _pinned>=0: _journal.set_line_as_first_visible(line)
	else: _journal.set_line_as_last_visible(line)

# Wait for the drawer to be visible before positioning wrapped lines.
func _restore_log() -> void:
	if is_instance_valid(_journal) and _journal.is_visible_in_tree():
		_focus_log.call_deferred()

func _reveal_latest() -> void:
	if not is_visible_in_tree() or not is_instance_valid(_scroll): return
	var index := _pinned if _pinned>=0 else (_active if _active>=0 else _lines.size()-1)
	if index>=0 and index<get_child_count():
		_scroll.ensure_control_visible.call_deferred(get_child(index))

static func _row(parent: Control, gap: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",gap)
	parent.add_child(row)
	return row

static func _label(parent: Control, caption: String, px: int, ink: Color, bold := false) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_override("font",BOLD if bold else FONT)
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",ink)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label

static func _clip(label: Label) -> void:
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.tooltip_text = label.text
	label.mouse_filter = MOUSE_FILTER_PASS
