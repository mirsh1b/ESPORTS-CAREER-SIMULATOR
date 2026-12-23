extends RefCounted

# A league fixture is not a FACEIT match. Use only its frozen registration,
# recorded sides and per-map board; do not resolve today's rosters or accounts.
const Sheet = preload("res://scripts/hltv_fixture_view.gd")
const Dates = preload("res://scripts/career_calendar.gd")
const Design = preload("res://scripts/cyber_design.gd")

static func slot(event: Dictionary,index: int) -> Dictionary:
	var field: Variant=event.get("teams")
	if not field is Array or index<0 or index>=field.size() or not field[index] is Dictionary: return {}
	return field[index]

static func team_name(event: Dictionary,index: int) -> String:
	var team:=slot(event,index)
	if team.is_empty(): return "—"
	var title:=str(team.get("name",""))
	var key:=str(team.get("key",""))
	# Old registration could substitute the opaque mix ID for a missing name.
	# In contrast, team_<founding nickname>_<number> is a real display name.
	if title.strip_edges().is_empty() or (title==key and key.begins_with("mix_") and key.trim_prefix("mix_").is_valid_int()):
		return "Команда №%d"%(index+1)
	var field: Array=event.get("teams",[])
	for other in range(field.size()):
		if other!=index and str(slot(event,other).get("name","")).strip_edges().nocasecmp_to(title.strip_edges())==0:
			return "%s  ·  №%d"%[title,index+1]
	return title

static func _has_board(data: Dictionary) -> bool:
	var board: Variant=data.get("scoreboard")
	if not board is Array: return false
	for entry in board:
		if entry is Dictionary and Sheet.recorded(entry.get("team")) and int(entry["team"]) in [0,1]: return true
	return false

static func map_links(ui,parent: Control,event: Dictionary,played: Dictionary) -> void:
	if played.is_empty() or str(played.get("kind",""))=="FORFEIT": return
	var maps: Array=played.get("maps",[])
	for i in range(maps.size()):
		if not maps[i] is Dictionary or not _has_board(maps[i]): continue
		var text: String="Статистика карт  ↗" if maps.size()>1 else "Статистика  ↗"
		var button:=Sheet.action(ui,parent,text,_open.bind(ui,event,played,i),Sheet.TEAL,-1,true)
		button.name="OpenCircuitMapStats"
		button.tooltip_text="Обе пятёрки: K / D / A, хедшоты, ADR и рейтинг по картам"
		button.disabled=Sheet.locked(ui)
		if button.disabled: button.tooltip_text="Дождись завершения текущего действия"
		return
	if str(played.get("kind",""))=="PLAYED":
		Sheet.note(ui,parent,"В записи нет таблицы игроков.")

static func _open(ui,event: Dictionary,played: Dictionary,index: int) -> void:
	if Sheet.locked(ui) or ui.get_node_or_null("OpenCircuitScore")!=null: return
	var dialog:=AcceptDialog.new()
	dialog.name="OpenCircuitScore"
	dialog.title=str(event.get("name","Open Circuit Cup"))+"  /  Статистика карт"
	dialog.ok_button_text="Закрыть"
	dialog.theme=Design.page_theme("TOURNAMENTS")
	var size: Vector2=ui.get_viewport_rect().size
	var width:=clampf(size.x-96.0,280.0,1280.0)
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size=Vector2(width,clampf(size.y-126.0,180.0,385.0 if width>=1230.0 else 620.0))
	dialog.add_child(scroll)
	var body:=Sheet.column(scroll,6)
	_show_map(ui,body,event,played,index)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	ui.add_child(dialog)
	dialog.popup_centered()

static func _show_map(ui,body: VBoxContainer,event: Dictionary,played: Dictionary,index: int) -> void:
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	var maps: Array=played.get("maps",[])
	if index<0 or index>=maps.size() or not maps[index] is Dictionary: return
	var current: Dictionary=maps[index]
	var heading:=Sheet.flow(body,8)
	var stage:=int(played.get("round",-1))
	if stage in [0,1]: Sheet.chip(ui,heading,"ПОЛУФИНАЛ" if stage==0 else "ФИНАЛ",Sheet.GOLD)
	if int(played.get("day",0))>0: Sheet.cell(ui,heading,Dates.display_date(int(played["day"])),0,Sheet.DIM)
	if maps.size()>1: Sheet.cell(ui,heading,"Серия  "+str(played.get("score","—")),0,Sheet.INK,true)
	if int(current.get("duration_minutes",0))>0: Sheet.cell(ui,heading,"%d мин"%int(current["duration_minutes"]),0,Sheet.DIM)
	if maps.size()==1:
		Sheet.cell(ui,heading,str(current.get("map","—"))+"  ·  "+str(current.get("score","—")),0,Sheet.INK,true,HORIZONTAL_ALIGNMENT_LEFT,16)
	else:
		var picks:=Sheet.flow(body,5)
		for i in range(maps.size()):
			if not maps[i] is Dictionary: continue
			var data: Dictionary=maps[i]
			var caption: String="%d  ·  %s   %s"%[i+1,str(data.get("map","—")),str(data.get("score","—"))]
			var item:=Sheet.action(ui,picks,caption,_show_map.bind(ui,body,event,played,i),Sheet.SKY,0,i==index)
			item.disabled=not _has_board(data)
			if item.disabled: item.tooltip_text="Таблица этой карты не сохранилась"
	var teams:=Sheet.grid(body,602,2)
	var scores:=str(current.get("score","")).split(":")
	for side in range(2):
		var id:=int(played.get("a" if side==0 else "b",-1))
		var title:=team_name(event,id) if id>=0 else ("Команда A" if side==0 else "Команда B")
		var points: String=scores[side] if scores.size()==2 else "—"
		var won:=id>=0 and int(current.get("winner",-1))==id
		_team(ui,teams,current.get("scoreboard",[]),side,title,points,won)
	Sheet.note(ui,body,"Эти данные сохранены на момент матча. HS — число хедшотов, ADR — средний урон за раунд. Прочерк означает, что данных нет.")

static func _team(ui,parent: Control,board: Array,side: int,title: String,points: String,won: bool) -> void:
	var tint:=Sheet.TEAL if won else Sheet.SKY
	var box:=Sheet.block(parent,tint,Sheet.PAPER,6)
	var heading:=Sheet.row(box)
	Sheet.cell(ui,heading,title,-1,tint,true,HORIZONTAL_ALIGNMENT_LEFT,16)
	if won: Sheet.chip(ui,heading,"ПОБЕДА",Sheet.TEAL)
	Sheet.cell(ui,heading,points,44,Sheet.INK,true,HORIZONTAL_ALIGNMENT_RIGHT,19)
	var table:=Sheet.column(Sheet.viewport(box),2)
	table.custom_minimum_size.x=580
	var labels:=Sheet.band(table,Sheet.EDGE,24)
	Sheet.cell(ui,labels,"Игрок",-1,Sheet.INK,true)
	Sheet.cell(ui,labels,"Роль",110,Sheet.DIM,true)
	Sheet.cell(ui,labels,"ELO",56,Sheet.DIM,true,HORIZONTAL_ALIGNMENT_RIGHT)
	Sheet.stats_titles(ui,labels)
	var count:=0
	for entry in board:
		if not entry is Dictionary or not Sheet.recorded(entry.get("team")) or int(entry["team"])!=side: continue
		var you:=str(entry.get("id",""))=="you"
		var fill:=Sheet.DEEP if count%2==0 else Color("#1b2e40")
		var line:=Sheet.band(table,fill.lerp(Sheet.TEAL,0.12) if you else fill,30)
		var nick:=str(entry.get("name","—"))
		Sheet.cell(ui,line,"Вы  ·  "+nick if you else nick,-1,Sheet.TEAL if you else Sheet.INK,you,HORIZONTAL_ALIGNMENT_LEFT,15)
		var role:=str(entry.get("role",""))
		Sheet.cell(ui,line,ui._t(role) if not role.is_empty() else "—",110,Sheet.DIM)
		var elo: Variant=entry.get("elo_before",entry.get("elo"))
		Sheet.cell(ui,line,str(int(elo)) if Sheet.recorded(elo) else "—",56,Sheet.DIM,false,HORIZONTAL_ALIGNMENT_RIGHT)
		Sheet.stats_values(ui,line,entry,true)
		count+=1
	if count==0: Sheet.note(ui,box,"Для этой стороны не сохранились данные игроков.")
