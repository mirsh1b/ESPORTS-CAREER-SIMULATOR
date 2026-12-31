extends CanvasLayer

const DecisionUI = preload("res://scripts/decision_ui.gd")

# Only a confirmed seven-field edit can reach the host. The benchmark has
# no save callback and never sends its profiles, results or lobby settings.
signal career_requested(base: Dictionary,values: Dictionary)
signal relations_requested
signal write_settled(success: bool)
signal skills_requested(query: String,position: int)

const Trial = preload("res://scripts/practice/round.gd")
const Arena = preload("res://scripts/dm_view/arena.gd")
const Trail = preload("res://scripts/dm_view/trail.gd")
const DM = preload("res://scripts/cybershoke.gd")
const BOLD = preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const INK := Color("#071315")
const TILE := Color("#112326")
const TEAL := Color("#53f3c9")
const PAPER := Color("#f0fbf7")
const LOW := Color("#aac4c3")
const EDGE := Color("#294347")
const AMBER := Color("#ffc386")
const RED := Color("#ff8c84")
const TITLES := {"aim":"Аим","reaction":"Реакция","crosshair":"Прицел","spray":"Контроль спрея",
	"movement":"Движение","positioning":"Позиционирование","consistency":"Стабильность"}

const EXTRA_TITLES := {"game_sense":"Чтение игры","utility":"Гранаты","communication":"Коммуникация","clutch":"Клатчи"}

# The normal arena's small view contract, deliberately not the real host.
# This controller has no 'career', SaveManager, roster or page callbacks.
var active_page := "CYBERSHOKE"
var dm_tab := "SERVERS"
var clock_speed_buttons: Array = []
var clock_toggle_buttons: Array = []
var dm_speed := 1.0
var dm_paused := false
var dm_lag_seconds := 0.0
var match_pacing_scale := 1.0

var _base: Dictionary = {}
var _draft: Dictionary = {}
var _sliders: Dictionary = {}
var _fields: Dictionary = {}
var _current_labels: Dictionary = {}
var _ovr_fields: Array[LineEdit] = []
var _ovr_grid: GridContainer
var _ovr_hint: Label
var _run_ratings := {}
var _limits: Dictionary = {}
var _save_button: Button
var _saving_notice: Label
var _saving := false
var _relations_count := 0
var _relations_note: Label
var _writing_relations := false
var _reveal: CheckBox
var _details: Control
var _search: LineEdit
var _selection: Label
var _index := 0
var _skill_cells := {}
var _invalid: Dictionary = {}
var _content: VBoxContainer
var _root: ColorRect
var _panel: Control
var _pause_button: Button
var _play_button: Button
var _population: OptionButton
var _equipment: OptionButton
var _prompt: Label
var _last: Label
var _preview: Label
var _previous := ""
var _previous_details := ""
var _trial: Trial
var _arena: Arena
var _sound_options: Dictionary = {}
var _debt := 0.0
var _tail := 0.0
var _owns_pause := false
var _closing := false

static func read_stats(source: Dictionary) -> Dictionary:
	return Trial.baseline(source)

static func can_enter(game) -> bool:
	if not is_instance_valid(game) or not game.is_inside_tree() or game.get_tree().paused: return false
	if not game.startup_complete or game.career.is_empty() or game.get_node_or_null("DrillStudio"): return false
	if game.match_busy or game.activity_busy or game.planner_running or game.dm_waiting or game.room_open: return false
	if game.role_selecting or game.clock_step_active or game._player_boundary_pending: return false
	if game.close_requested or game.closing_career or game._returning_to_menu or game._close_save_failed: return false
	if game.get_node_or_null("RestOptions") or is_instance_valid(game.role_choice_window): return false
	for popup in [game.exit_dialog,game.menu_return_confirmation]:
		if is_instance_valid(popup) and popup.visible: return false
	var state: Variant = game.career.get("cybershoke",{})
	if not state is Dictionary or not state.get("session",{}) is Dictionary or not state.get("session",{}).is_empty(): return false
	return Trial.free_lane()

func present(stats: Dictionary,limits: Dictionary={},contacts: int=0) -> void:
	var permit = get_node_or_null("/root/PracticePermit")
	if not is_instance_valid(permit) or not permit.available():
		queue_free()
		return
	if not Trial.valid(stats) or _owns_pause or get_tree().paused or not Trial.free_lane():
		queue_free()
		return
	name="DrillStudio"
	layer=90
	process_mode=Node.PROCESS_MODE_ALWAYS
	_base=stats.duplicate()
	_limits=limits.duplicate()
	_relations_count=contacts
	_draft=_base.duplicate()
	_release_focus()
	# Don't toggle the real career's pause/speed controls, even temporarily.
	_owns_pause=true
	get_tree().paused=true
	_root=ColorRect.new()
	_root.color=INK
	_root.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pad := MarginContainer.new()
	_root.add_child(pad)
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]: pad.add_theme_constant_override("margin_"+edge,18)
	_content=_stack(pad,14)
	var bar := _line(_content,14)
	_text(bar,"CYBERSHOKE",24,TEAL,true)
	_text(bar," / ",20,LOW)
	_text(bar,"ТЕСТОВЫЕ СТАТЫ",22,AMBER,true)
	_spacer(bar)
	_text(bar,"Карьера на паузе  ·  проба без записи",19,LOW)
	_pause_button=_button(bar,"Пауза",_toggle_pause)
	_pause_button.hide()
	clock_toggle_buttons.append(_pause_button)
	_button(bar,"В карьеру   ×",_close)
	_editor()
	_saving_notice=_text(_content,"Применяем изменения персонажа…",22,TEAL,true)
	_saving_notice.hide()
	set_process(false)

func _editor() -> void:
	var scroll := ScrollContainer.new()
	_panel=scroll
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	_content.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	center.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var card := _stack(center,12)
	card.custom_minimum_size.x=clampf(get_viewport().get_visible_rect().size.x-88.0,1020.0,1570.0)
	var title := _line(card,10)
	_text(title,"Редактор персонажа",34,PAPER,true,true)
	_text(title,"Пресет на все 7",19,LOW)
	for value in [30,60,90]: _button(title,str(value),_preset.bind(value))
	_button(title,"Сбросить",_preset.bind(-1))
	var intro := "Проба не меняет карьеру. Подтверждённые правки действуют сразу и записываются при автосохранении или обычном выходе."
	if _limits.is_empty(): intro="Проба не меняет карьеру. Правки сейчас недоступны."
	_text(card,intro,17,LOW).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if not skills_requested.get_connections().is_empty(): _editor_tools(card)
	var groups := _line(card,16)
	_group(groups,"01   /   Точность",["aim","crosshair","reaction","spray"])
	_group(groups,"02   /   Движение и стабильность",["movement","positioning","consistency"])
	var lower := _tile(card,14)
	lower.add_theme_constant_override("separation",10)
	var controls := _line(lower,14)
	_text(controls,"Проба   /   01:00",22,TEAL,true)
	_spacer(controls)
	_text(controls,"Участники",19,LOW)
	_population=_select(controls)
	for count in Trial.SIZES: _population.add_item("Вы + %d копий"%(count-1) if count!=5 else "Вы + 4 копии")
	_population.select(1)
	_population.item_selected.connect(_resize_lobby)
	_text(controls,"Общий слот",19,LOW)
	_equipment=_select(controls)
	for choice in DM.WEAPONS: _equipment.add_item(choice)
	_equipment.select(0)
	var heading := _line(lower,10)
	_text(heading,"OVR по местам",18,PAPER,true)
	_ovr_hint=_text(heading,"",16,LOW,false,true)
	_ovr_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_button(heading,"Сбросить OVR",_reset_ovrs)
	_ovr_grid=GridContainer.new()
	_ovr_grid.columns=5
	_ovr_grid.add_theme_constant_override("h_separation",15)
	_ovr_grid.add_theme_constant_override("v_separation",6)
	lower.add_child(_ovr_grid)
	_last=_text(card,"",19,PAPER)
	_preview=_text(card,"",19,LOW)
	_last.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_preview.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_last.hide()
	_preview.hide()
	var bottom := _line(card,12)
	_prompt=_text(bottom,"",17,TEAL,false,true)
	_prompt.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_save_button=_button(bottom,"Применить к карьере",_request_save)
	_save_button.visible=not _limits.is_empty() and not career_requested.get_connections().is_empty()
	_save_button.tooltip_text="Только семь характеристик игрока. Настройки OVR и результаты пробы не переносятся."
	_play_button=_button(bottom,"Начать пробу   →",_start,true)
	_resize_lobby(_population.selected)

func _editor_tools(card: Control) -> void:
	var tools := _line(card,14)
	_reveal=CheckBox.new()
	_reveal.text="Показывать навыки"
	_reveal.add_theme_font_size_override("font_size",18)
	_reveal.tooltip_text="Точные числа из карьеры только в этом окне. Изученность игроков не меняется."
	_reveal.toggled.connect(_toggle_skills)
	tools.add_child(_reveal)
	_relations_note=_text(tools,"",15,LOW,false,true)
	_relations_note.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	_relations_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var relations := _button(tools,"Отношения со всеми: 100",_request_relations)
	relations.disabled=_relations_count==0 or relations_requested.get_connections().is_empty()
	relations.tooltip_text="Нужен активный FACEIT с доступными игроками." if relations.disabled else "Только ваши отношения с активными игроками FACEIT. Потребуется подтверждение."
	var body := _tile(card,12)
	_details=body.get_parent()
	_details.hide()
	body.add_theme_constant_override("separation",8)
	var controls := _line(body,10)
	_search=LineEdit.new()
	_search.placeholder_text="Поиск по нику"
	_search.clear_button_enabled=true
	_search.custom_minimum_size=Vector2(235,40)
	_search.add_theme_font_size_override("font_size",17)
	_search.add_theme_stylebox_override("normal",_style(INK,EDGE,8,7))
	_search.add_theme_stylebox_override("focus",_style(INK,TEAL,8,7))
	_search.text_changed.connect(func(_value: String): _read_skills(0))
	controls.add_child(_search)
	_button(controls,"‹",func(): _read_skills(_index-1))
	_selection=_text(controls,"",17,PAPER,true,true)
	_selection.clip_text=true
	_selection.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	_selection.mouse_filter=Control.MOUSE_FILTER_PASS
	_button(controls,"›",func(): _read_skills(_index+1))
	var grid := GridContainer.new()
	grid.columns=4
	grid.add_theme_constant_override("h_separation",15)
	grid.add_theme_constant_override("v_separation",7)
	body.add_child(grid)
	for key in ["ovr"]+TITLES.keys()+EXTRA_TITLES.keys():
		var cell := _line(grid,5)
		cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var title := _text(cell,str(TITLES.get(key,EXTRA_TITLES.get(key,"OVR"))),15,LOW,false,true)
		title.clip_text=true
		title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		var value := _text(cell,"—",16,TEAL,true)
		value.mouse_filter=Control.MOUSE_FILTER_PASS
		_skill_cells[key]=value

func _toggle_skills(enabled: bool) -> void:
	_details.visible=enabled
	if enabled:
		_read_skills(0)
	else:
		_search.text=""
		skills_result({})

func _read_skills(position: int) -> void:
	if not editor_ready(false): return
	skills_result({})
	skills_requested.emit(_search.text,position)

func skills_result(row: Dictionary) -> void:
	_index=int(row.get("index",0))
	_selection.text="Ничего не найдено"
	var values: Dictionary=row.get("values",{})
	var previous: Dictionary=row.get("previous",{})
	if not row.is_empty():
		var note := " · Δ за день" if not previous.is_empty() else ""
		_selection.text="%s   ·   %d/%d   ·   День %d%s"%[row.name,_index+1,row.total,row.day,note]
	_selection.tooltip_text=_selection.text
	for key in _skill_cells:
		var cell: Label=_skill_cells[key]
		cell.text="—"
		cell.tooltip_text="Нет данных"
		if not values.has(key): continue
		var current := float(values[key])
		cell.text=_number(current)
		cell.tooltip_text="Сейчас: "+str(current)
		if previous.has(key):
			var delta := current-float(previous[key])
			if absf(delta)>=0.05: cell.text+="  %+.1f"%delta
			cell.tooltip_text+="\nВчера: "+str(previous[key])

func _request_relations() -> void:
	if _closing or _saving or _trial!=null or _relations_count<1: return
	var text := "Изменятся только ваши отношения с активными NPC\nна текущем аккаунте FACEIT. Игроков: %d.\n\n"%_relations_count
	text+="Доверие и сыгранность: 100/100. Напряжение: 0/100.\nОтношение в профиле: +10 из +10.\n\n"
	text+="Применится в этой карьере. Не создаёт друзей или матчей.\nLINK, связи между NPC и ваши тестовые навыки не изменятся."
	_confirmation("Применить отношения",text,_confirm_relations)

func _confirm_relations() -> void:
	if _closing or _saving or _trial!=null or not _owns_pause or not get_tree().paused: return
	if _relations_count<1 or relations_requested.get_connections().is_empty(): return
	_writing_relations=true
	_begin_write("Применяем отношения…")
	relations_requested.emit()

func _group(parent: Control,title: String,keys: Array) -> void:
	var card := _tile(parent,17)
	_text(card,title,23,PAPER,true)
	var line := _line(card,12)
	_text(line,"Характеристика",17,LOW,false,true).custom_minimum_size.x=195
	_text(line,"Сейчас",17,LOW).custom_minimum_size.x=82
	_text(line,"0  —  100",17,LOW,false,true).custom_minimum_size.x=112
	_text(line,"Тест",17,TEAL,true).custom_minimum_size.x=83
	for key in keys:
		var row := _line(card,12)
		_text(row,TITLES[key],20,PAPER,false,true).custom_minimum_size.x=195
		var current := _text(row,_number(_base[key]),19,LOW)
		current.custom_minimum_size.x=82
		_current_labels[key]=current
		var slider := HSlider.new()
		slider.min_value=0
		slider.max_value=100
		slider.step=0.1
		slider.value=_base[key]
		slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		slider.custom_minimum_size=Vector2(112,38)
		slider.add_theme_stylebox_override("slider",_style(Color("#304f52"),Color.TRANSPARENT,3,3))
		for state in ["grabber_area","grabber_area_highlight"]:
			slider.add_theme_stylebox_override(state,_style(TEAL,Color.TRANSPARENT,3,3))
		slider.tooltip_text=TITLES[key]+"  ·  0–100"
		slider.value_changed.connect(_slide.bind(key))
		row.add_child(slider)
		_sliders[key]=slider
		var entry := LineEdit.new()
		entry.text=_number(_base[key])
		entry.custom_minimum_size=Vector2(83,47)
		entry.alignment=HORIZONTAL_ALIGNMENT_CENTER
		entry.add_theme_font_size_override("font_size",19)
		entry.add_theme_color_override("font_color",TEAL)
		entry.add_theme_color_override("caret_color",TEAL)
		entry.add_theme_stylebox_override("normal",_style(INK,EDGE,8,7))
		entry.add_theme_stylebox_override("focus",_style(Color.TRANSPARENT,TEAL,8,7))
		entry.tooltip_text="От 0 до 100. Десятые через точку или запятую."
		entry.text_changed.connect(_edit.bind(key))
		row.add_child(entry)
		_fields[key]=entry

func _number(value: float) -> String:
	return ("%.1f"%value).trim_suffix(".0")

func _skill_number(value: float) -> String:
	return ("%.2f"%value).trim_suffix("0").trim_suffix(".0")

func _preset(value: int) -> void:
	for key in _fields:
		var amount: float = float(_base[key]) if value<0 else float(value)
		_draft[key]=amount
		_sliders[key].set_value_no_signal(amount)
		_fields[key].text=_number(amount)
	_invalid.clear()
	_refresh()

func _slide(amount: float,key: String) -> void:
	_draft[key]=amount
	_fields[key].text=_number(amount)
	_invalid.erase(key)
	_refresh()

func _parse(input: String,maximum: float) -> float:
	var trimmed := input.strip_edges().replace(",",".")
	if trimmed.is_empty() or trimmed.length()>5: return -1.0
	var parts := trimmed.split(".")
	if parts.size()>2 or parts[0].is_empty() or parts[0].length()>3: return -1.0
	if parts.size()==2 and parts[1].length()!=1: return -1.0
	for part in parts:
		for digit in part:
			if not "0123456789".contains(digit): return -1.0
	var amount := trimmed.to_float()
	return amount if amount<=maximum else -1.0

func _edit(input: String,key: String) -> void:
	var amount := _parse(input,100.0)
	if amount>=0.0:
		_draft[key]=amount
		_sliders[key].set_value_no_signal(amount)
		_invalid.erase(key)
	else:
		_invalid[key]=true
	_refresh()

# Seat zero belongs to the player. Keep only the overlapping seats when
# resizing; an invalid, removed field must never block the smaller lobby.
func _resize_lobby(choice: int) -> void:
	if choice<0 or choice>=Trial.SIZES.size(): return
	var total: int=Trial.SIZES[choice]
	while _ovr_fields.size()>total:
		var removed: LineEdit=_ovr_fields.pop_back()
		var cell := removed.get_parent()
		_ovr_grid.remove_child(cell)
		cell.queue_free()
	for seat in range(_ovr_fields.size(),total):
		var cell := _line(_ovr_grid,6)
		cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var title := "Вы" if seat==0 else "Копия %02d"%seat
		_text(cell,title,16,TEAL if seat==0 else LOW,seat==0,true)
		var entry := LineEdit.new()
		entry.name="PracticeOVR%d"%seat
		entry.alignment=HORIZONTAL_ALIGNMENT_CENTER
		entry.custom_minimum_size=Vector2(102,35)
		entry.add_theme_font_size_override("font_size",16)
		entry.add_theme_color_override("font_placeholder_color",LOW)
		entry.add_theme_stylebox_override("normal",_style(INK,EDGE,7,5))
		entry.add_theme_stylebox_override("focus",_style(INK,TEAL,7,5))
		var source := "ваши ползунки «Тест»" if seat==0 else "значения «Сейчас»"
		entry.tooltip_text=title+" · OVR только в пробе. Пустое поле: "+source+" и ещё четыре навыка по 50.\nВведённый OVR пересчитывает десять навыков, но не стабильность."
		entry.text_changed.connect(func(_value: String): _refresh())
		cell.add_child(entry)
		_ovr_fields.append(entry)
	_refresh()

func _reset_ovrs() -> void:
	for entry in _ovr_fields: entry.text=""
	_refresh()

func _targets() -> Dictionary:
	var targets := {}
	for seat in _ovr_fields.size():
		var raw := _ovr_fields[seat].text.strip_edges()
		if not raw.is_empty(): targets[seat]=_parse(raw,Trial.MAX_OVR)
	return targets

func _rating_hint(targets: Dictionary,automatic: float,invalid: bool) -> void:
	var manual := targets.has(0)
	var target := float(targets.get(0,automatic))
	_ovr_hint.add_theme_color_override("font_color",AMBER if manual else LOW)
	if invalid or target < 0:
		_ovr_hint.text="Исправьте значения. Пустое поле OVR включает авторасчёт."
	elif not manual:
		_ovr_hint.text="0–%d  ·  Вы: авто %s по ползункам «Тест». Копии в авто берут навыки из «Сейчас»."%[int(Trial.MAX_OVR),_number(automatic)]
	elif is_equal_approx(target,automatic):
		_ovr_hint.text="Вы: OVR %s задан вручную и совпадает с авто. Очистите поле, чтобы OVR менялся с ползунками."%_number(target)
	else:
		var aim := Trial.preview_aim(_draft,target)
		_ovr_hint.text="Вы: OVR %s пересчитывает навыки пробы. Аим: %s → %s. Очистите «Вы» для авто %s."%[_number(target),_number(_draft.aim),_skill_number(aim),_number(automatic)]

func _refresh() -> void:
	var changed: int = 0
	for key in _fields:
		_fields[key].add_theme_color_override("font_color",RED if _invalid.has(key) else TEAL)
		if not is_equal_approx(float(_draft[key]),float(_base[key])): changed+=1
	var targets := _targets()
	var auto_player := Trial.default_ovr(_draft)
	var auto_copy := _number(Trial.default_ovr(_base))
	for seat in _ovr_fields.size():
		var entry := _ovr_fields[seat]
		entry.placeholder_text="авто "+(_number(auto_player) if seat==0 else auto_copy)
		var tint := AMBER if seat==0 else TEAL
		entry.add_theme_color_override("font_color",RED if float(targets.get(seat,0.0))<0.0 else tint)
	var invalid_stats := not _invalid.is_empty() or not Trial.valid(_draft)
	_rating_hint(targets,auto_player,invalid_stats)
	_save_button.disabled=invalid_stats or changed==0 or _saving
	_play_button.disabled=invalid_stats or not Trial.valid_ovrs(_ovr_fields.size(),targets) or _saving
	_prompt.text="Изменено навыков: %d / 7  ·  Esc — в карьеру"%changed
	_prompt.add_theme_color_override("font_color",TEAL)
	if invalid_stats: _warn("Характеристики: 0–100, до одного знака после запятой.")
	elif _play_button.disabled: _warn("OVR: 0–%d, до одного знака после запятой, или оставьте поле пустым."%int(Trial.MAX_OVR))

func _request_save() -> void:
	if _closing or _saving or _trial!=null or _save_button.disabled or not _save_button.visible: return
	var values := _base.duplicate()
	var lines := PackedStringArray(["Изменить текущего персонажа?",""])
	for key in TITLES:
		var before := float(_base[key])
		var requested := float(_draft[key])
		if is_equal_approx(requested,before): continue
		var next := minf(requested,float(_limits[key]))
		if is_equal_approx(next,before): continue
		values[key]=next
		var note := " (предел карьеры)" if next<requested else ""
		lines.append("%s: %s → %s%s"%[TITLES[key],_number(before),_number(next),note])
	if values==_base:
		_warn("Значения уже на пределе карьеры. Сохранять нечего.")
		return
	lines.append("\nOVR лобби, копии и результаты пробы не сохраняются.")
	_confirmation("Применить к карьере","\n".join(lines),_confirm_save.bind(values))

func _confirmation(title: String,message: String,accepted: Callable) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title=title
	dialog.dialog_text=message
	dialog.ok_button_text="Применить"
	dialog.cancel_button_text="Отмена"
	dialog.canceled.connect(dialog.queue_free)
	dialog.confirmed.connect(accepted,CONNECT_ONE_SHOT)
	dialog.confirmed.connect(dialog.queue_free)
	add_child(dialog)
	DecisionUI.ask(dialog,"КАРЬЕРА   /   РЕДАКТОР",DecisionUI.MINT,"Применить",504)
	dialog.get_cancel_button().grab_focus()

func _confirm_save(values: Dictionary) -> void:
	if _closing or _saving or _trial!=null or not _owns_pause or not get_tree().paused: return
	if not Trial.valid(values) or career_requested.get_connections().is_empty(): return
	_begin_write("Применяем изменения персонажа…")
	career_requested.emit(_base.duplicate(),values)

func _begin_write(message: String) -> void:
	_saving=true
	_panel.hide()
	_saving_notice.text=message
	_saving_notice.show()

func editor_ready(writing: bool) -> bool:
	if not writing and (not is_instance_valid(_reveal) or not _reveal.button_pressed): return false
	return _saving==writing and not _closing and _owns_pause and _trial==null and get_tree().paused

func save_result(error: String,values: Dictionary) -> void:
	if not _saving: return
	_saving=false
	_saving_notice.hide()
	_panel.show()
	if _writing_relations:
		_writing_relations=false
		_relations_note.text="Отношения применены. Игроков: %d."%_relations_count if error.is_empty() else error
		_relations_note.add_theme_color_override("font_color",TEAL if error.is_empty() else AMBER)
	elif not error.is_empty():
		_warn(error)
	else:
		_base=values.duplicate()
		_read_skills(_index)
		for key in _current_labels: _current_labels[key].text=_number(_base[key])
		_preset(-1)
		_prompt.text="Характеристики применены. Запись при автосохранении или выходе."
	# The host has now either published the candidate to its live profile
	# or returned an error. Only now may an exit capture the live profile.
	write_settled.emit(error.is_empty())

func _warn(message: String) -> void:
	_prompt.text=message
	_prompt.add_theme_color_override("font_color",RED)

func _start() -> void:
	if _closing or _saving or _trial!=null or not _invalid.is_empty() or not Trial.valid(_draft): return
	var choice: int = _population.selected
	if choice<0 or choice>=Trial.SIZES.size(): return
	var targets := _targets()
	if _ovr_fields.size()!=Trial.SIZES[choice] or not Trial.valid_ovrs(Trial.SIZES[choice],targets): return
	var candidate := Trial.new()
	if not candidate.begin(_draft,_base,Trial.SIZES[choice],_equipment.selected,targets):
		candidate.stop()
		_warn("Арена недоступна. Закройте другие тренировки и повторите.")
		return
	_trial=candidate
	dm_paused=false
	dm_speed=1.0
	dm_lag_seconds=0.0
	_debt=0.0
	_tail=0.0
	_panel.hide()
	_pause_button.text="Пауза"
	_pause_button.show()
	_release_focus()
	_sound_options={
		"volume":Arena._volume,"muted":Arena._muted,"quality":Arena._quality,
		"last_audible":Arena._last_audible_volume,
	}
	_arena=Arena.new()
	# Keep one frozen UI label per ID. The TAB order changes during the minute.
	_run_ratings={}
	for entry in _trial.rows:
		var suffix := "" if targets.has(int(entry.slot)+1) else " · авто"
		_run_ratings[str(entry.id)]=_number(float(entry.practice_ovr))+suffix
	_arena._board.practice_ratings=_run_ratings
	_arena.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_content.add_child(_arena)
	_arena.setup(self,_trial.active,_trial.rows,"ПРОБА   /   01:00",[],get_viewport().get_visible_rect().size)
	_arena.display.custom_minimum_size.y=380.0
	_arena.display.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_arena._watch_button.hide()
	_arena._table_button.hide()
	_arena._leave.text="К характеристикам"
	set_process(true)

func practice_only() -> bool:
	return true

func _dm_clock_available() -> bool:
	return _trial!=null and not _closing

func _set_clock_speed(speed: float,_local: bool=true) -> void:
	if not _dm_clock_available() or speed not in [1.0,2.0,3.0,4.0]: return
	dm_speed=speed
	for control in clock_speed_buttons:
		control.set_pressed_no_signal(is_equal_approx(speed,float(control.get_meta("clock_speed"))))

func _toggle_pause() -> void:
	if not _dm_clock_available(): return
	dm_paused=not dm_paused
	_pause_button.text="Продолжить" if dm_paused else "Пауза"

func _process(delta: float) -> void:
	if _closing or _trial==null: return
	if not get_tree().paused:
		_close()
		return
	if dm_paused: return
	if _tail>0.0:
		_tail-=delta*dm_speed
		if _tail<=0.0: _finish(true)
		return
	_debt+=delta*dm_speed*Trail.HZ
	var ticks: int = mini(12,floori(_debt))
	for _step in ticks:
		if not _trial.tick():
			_finish(false)
			_warn("Проба остановлена: арена недоступна. Результат не засчитан.")
			return
		_debt-=1.0
		var elapsed: int = int(_trial.active.elapsed_ticks)
		if elapsed%Trail.WINDOW==0: _arena.sync(_trial.active,_trial.rows)
		if elapsed>=Trail.TICKS_PER_MINUTE:
			# Let the final already-settled receipt finish playing. No new ticks.
			_tail=float(Trail.WINDOW)/float(Trail.HZ)
			return
	dm_lag_seconds=maxf(0.0,(_debt-1.0)/float(Trail.HZ))

func _dm_leave() -> void:
	if _trial!=null: _finish(false)

func _result_details(stats: Dictionary) -> String:
	var lines := PackedStringArray(["Ваши навыки в пробе после расчёта OVR"])
	for key in TITLES: lines.append(TITLES[key]+"   "+_skill_number(float(stats[key])))
	for key in EXTRA_TITLES: lines.append(EXTRA_TITLES[key]+"   "+_skill_number(float(stats[key])))
	lines.append("OVR по местам")
	for seat in range(0,_trial.rows.size(),2):
		var pair := PackedStringArray()
		for i in range(seat,mini(seat+2,_trial.rows.size())):
			var entry: Dictionary=_trial.rows[i]
			pair.append("%s: %s"%[entry.name,_run_ratings[entry.id]])
		lines.append("     /     ".join(pair))
	return "\n".join(lines)

func _finish(completed: bool) -> void:
	if _trial==null or _closing: return
	set_process(false)
	var session: Dictionary = _trial.active
	if completed:
		var headshots: String = "%.1f%%"%(100.0*int(session.hs)/int(session.k)) if int(session.k)>0 else "—"
		var summary: String = "%s   ·   %d игроков   ·   K/D  %d / %d   ·   HS  %s"%[session.weapon,_trial.rows.size(),session.k,session.d,headshots]
		var stats := _trial.applied_stats()
		summary="Вы: OVR %s   ·   Аим %s   ·   "%[_run_ratings["you"],_skill_number(float(stats.aim))]+summary
		_last.text="Последняя проба   /   "+summary
		_last.mouse_filter=Control.MOUSE_FILTER_PASS
		_last.tooltip_text=_result_details(stats)
		_preview.mouse_filter=Control.MOUSE_FILTER_PASS
		_preview.tooltip_text=_previous_details
		_previous_details=_last.tooltip_text
		_last.show()
		_preview.text="Предыдущая   /   "+_previous
		_preview.visible=not _previous.is_empty()
		_previous=summary
	_discard()
	_pause_button.hide()
	_panel.show()
	_refresh()
	if not completed: _warn("Проба прервана. Можно поменять значения и повторить.")

func _discard() -> void:
	_run_ratings={}
	if is_instance_valid(_arena):
		_arena.hide()
		_arena.queue_free()
		_arena=null
	if _trial!=null:
		_trial.stop()
		_trial=null
	if not _sound_options.is_empty():
		Arena._volume=_sound_options.volume
		Arena._muted=_sound_options.muted
		Arena._quality=_sound_options.quality
		Arena._last_audible_volume=_sound_options.last_audible
		_sound_options.clear()
	clock_speed_buttons.clear()
	_debt=0.0
	_tail=0.0

func _input(event: InputEvent) -> void:
	if _closing or not event is InputEventKey or not event.pressed or event.echo or event.keycode!=KEY_ESCAPE: return
	for popup in find_children("*","Window",true,false):
		if popup is Window and popup.visible: return
	get_viewport().set_input_as_handled()
	if _trial!=null: _dm_leave()
	else: _close()

# The host owns WM_CLOSE_REQUEST. Relinquish this layer's pause before
# the host takes its own, regardless of scene-tree notification order.
func close_for_exit() -> void:
	if _saving: return
	_close()
	_release_pause()

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and _trial!=null and not dm_paused:
		_toggle_pause()

func _release_focus() -> void:
	var focus: Control = get_viewport().gui_get_focus_owner()
	if is_instance_valid(focus): focus.release_focus()

func _close() -> void:
	if _closing or _saving: return
	_closing=true
	_release_focus()
	_discard()
	hide()
	queue_free()

func _exit_tree() -> void:
	# This path also runs when the host scene disappears without a UI press.
	_discard()
	_base.clear()
	_draft.clear()
	_release_pause()

func _release_pause() -> void:
	if _owns_pause:
		_owns_pause=false
		get_tree().paused=false

func _style(bg: Color,border: Color,radius: int,padding: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color=bg
	s.border_color=border
	s.set_corner_radius_all(radius)
	s.set_border_width_all(1)
	s.set_content_margin_all(padding)
	return s

func _text(parent: Control,caption: String,points: int,tint: Color,bold: bool=false,expand: bool=false) -> Label:
	var label := Label.new()
	label.text=caption
	label.add_theme_font_size_override("font_size",points)
	label.add_theme_color_override("font_color",tint)
	if bold: label.add_theme_font_override("font",BOLD)
	if expand: label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	parent.add_child(label)
	return label

func _line(parent: Control,gap: int) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",gap)
	parent.add_child(line)
	return line

func _stack(parent: Control,gap: int) -> VBoxContainer:
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",gap)
	parent.add_child(stack)
	return stack

func _tile(parent: Control,padding: int) -> VBoxContainer:
	var box := PanelContainer.new()
	box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	box.add_theme_stylebox_override("panel",_style(TILE,EDGE,13,padding))
	parent.add_child(box)
	return _stack(box,14)

func _spacer(parent: Control) -> void:
	var gap := Control.new()
	gap.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(gap)

func _select(parent: Control) -> OptionButton:
	var field := OptionButton.new()
	field.add_theme_font_size_override("font_size",19)
	field.get_popup().add_theme_font_size_override("font_size",19)
	field.custom_minimum_size=Vector2(185,46)
	field.add_theme_color_override("font_color",PAPER)
	field.add_theme_stylebox_override("normal",_style(INK,EDGE,8,11))
	field.add_theme_stylebox_override("hover",_style(INK,TEAL,8,11))
	parent.add_child(field)
	return field

func _button(parent: Control,caption: String,action: Callable,major: bool=false) -> Button:
	var button := Button.new()
	button.text=caption
	button.custom_minimum_size=Vector2(205 if major else 65,53 if major else 43)
	button.add_theme_font_override("font",BOLD)
	button.add_theme_font_size_override("font_size",20 if major else 18)
	for state in ["normal","hover","pressed"]:
		var hot: bool = state!="normal"
		button.add_theme_stylebox_override(state,_style(TEAL.lightened(0.16) if major and hot else (TEAL if major else TILE),TEAL if hot else EDGE,8,10))
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		button.add_theme_color_override(key,INK if major else PAPER)
	button.pressed.connect(action)
	parent.add_child(button)
	return button
