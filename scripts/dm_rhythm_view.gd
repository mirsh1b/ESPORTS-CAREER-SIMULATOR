extends RefCounted

# Read a single settled receipt. A phase is the last stored observation in
# the interval, while focus and online are time-weighted sums. Partial 3D
# minutes can already be in the score without ever reaching this timeline.
const Studio = preload("res://scripts/dm_studio.gd")
const Period = preload("res://scripts/dm_period_view.gd")
const Clock = preload("res://scripts/dm_session_clock.gd")
const PHASES := {"COLD":"Холодный старт","WARMING":"Разогрев","PEAK":"Пик","FADING":"Спад фокуса","IDLE":"Нет соперников"}

static func _average(value: Variant,minutes: int,focus: bool) -> String:
	if not (value is int or value is float) or not is_finite(float(value)) or value<0: return "—"
	var average := float(value)/minutes
	if focus: return "%.0f%%"%average if average<=100.0 else "—"
	return "%.1f"%average

static func _parts(session: Dictionary,ticks: int) -> Array:
	var rows := []
	var total := Period.count(session,"minutes")
	var recorded := floori(float(ticks)/Clock.MINUTE) if ticks>=0 else -1
	var previous := 0
	if not session.get("timeline") is Array: return rows
	for part in session["timeline"]:
		if not part is Dictionary: continue
		var first := Period.count(part,"start")
		var minutes := Period.count(part,"minutes")
		if first<previous or minutes<=0: continue
		var end := first+minutes
		if (total>=0 and end>total) or (recorded>=0 and end>recorded): continue
		previous=end
		var k := Period.count(part,"k")
		var code := str(part.get("phase",""))
		var phase: String=PHASES.get(code,"—")
		var pace := float(k)/minutes if k>=0 else -1.0
		var span := "%d–%d"%[first,end]
		var display := [span,Period.score(part),Period.ratio(part),Period.heads(part),
			_average(part.get("focus_sum"),minutes,true),_average(part.get("opponents_sum"),minutes,false),
			phase,"%.2f"%pace if pace>=0 else "—"]
		rows.append({"cells":display,"minutes":minutes,"pace":pace,"end":end,"peak":code=="PEAK"})
	return rows

static func render(parent: Control,session: Dictionary,clock: Dictionary,dialog: bool=false,compact: bool=false) -> Dictionary:
	if session.is_empty(): return {}
	var ticks := int(clock["ticks"])
	var rows := _parts(session,ticks)
	var box := Studio.tile(parent)
	Studio.copy(box,"По отрезкам" if dialog else "Динамика последней тренировки",18,Studio.INK,true,true)
	if rows.is_empty():
		var note := "За эту тренировку нет сохранённой разбивки по минутам."
		if ticks>0 and ticks<Clock.MINUTE: note="Тренировка короче минуты. Для разбивки нужна хотя бы одна полная минута."
		Studio.copy(box,note,14,Studio.MUTE,false,true)
		return {}
	var covered := 0
	for row in rows: covered+=int(row["minutes"])
	var scope := "В разбивке: %d полн. мин.   ·   Вся тренировка: %s."%[covered,clock["elapsed"]]
	var missing := int(rows.back()["end"])>covered or Period.count(session,"minutes")>covered or ticks>covered*Clock.MINUTE
	if missing: scope+=" В таблице только полные минуты с сохранившейся разбивкой."
	Studio.copy(box,scope,14,Studio.GOLD if missing else Studio.MINT,true,true)
	var guide := "Фокус и число соперников усреднены. Фаза показана на конец отрезка."
	if compact: guide+=" Наведи на строку для всех показателей."
	Studio.copy(box,guide,14,Studio.MUTE,false,true)

	var table := Tree.new()
	table.name="DMVisitRhythm" if dialog else "DMRhythmHistory"
	var labels := ["Мин.","Ф / С","K/D","HS%","Фокус","Соп.","Фаза в конце","Ф/мин"]
	var widths := [63,67,55,50,59,48,144,59]
	var visible := [0,1,7,4,6] if compact else [0,1,2,3,4,5,6,7]
	table.columns=visible.size()
	table.column_titles_visible=true
	table.hide_root=true
	table.select_mode=Tree.SELECT_ROW
	table.custom_minimum_size.y=mini(230 if dialog else 345,59+rows.size()*32)
	table.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	table.add_theme_stylebox_override("panel",Studio.slab(Studio.BG,Studio.EDGE,5))
	table.add_theme_font_size_override("font_size",14 if dialog else 16)
	table.add_theme_font_size_override("title_button_font_size",14)
	table.add_theme_constant_override("v_separation",4)
	for col in visible.size():
		var index := int(visible[col])
		table.set_column_title(col,labels[index])
		table.set_column_title_alignment(col,HORIZONTAL_ALIGNMENT_CENTER)
		table.set_column_custom_minimum_width(col,widths[index])
		if index==6: table.set_column_expand_ratio(col,2)
	box.add_child(table)
	var root := table.create_item()
	for row in rows:
		var item := table.create_item(root)
		var cells: Array=row["cells"]
		var hint := "%s мин.  ·  Фраги / смерти: %s  ·  K/D: %s  ·  HS: %s\nФокус: %s  ·  Соперников: %s  ·  В конце: %s  ·  Фрагов/мин: %s"%cells
		for col in visible.size():
			var index := int(visible[col])
			item.set_text(col,cells[index])
			item.set_text_alignment(col,HORIZONTAL_ALIGNMENT_CENTER)
			item.set_tooltip_text(col,hint)
			if index==4: item.set_custom_color(col,Studio.ICE)
			if index==7 and row["pace"]>=0: item.set_custom_color(col,Studio.MINT)
	return {"table":table,"box":box,"rows":rows}
