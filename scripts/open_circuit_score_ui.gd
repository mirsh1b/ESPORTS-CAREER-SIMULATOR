extends RefCounted

# A league fixture is not a FACEIT match. Use only its frozen registration,
# recorded sides and per-map board; do not resolve today's rosters or accounts.
const Sheet = preload("res://scripts/hltv_fixture_view.gd")
const Record = preload("res://scripts/open_circuit_stats/record.gd")
const Report = preload("res://scripts/open_circuit_stats/window.gd")


static func slot(event:Dictionary,index:int)->Dictionary:return Record.team(event,index)
static func team_name(event:Dictionary,index:int)->String:return Record.team_name(event,index)
static func _has_board(data:Dictionary)->bool:return Record.has_board(data)

static func map_links(ui,parent:Control,event:Dictionary,played:Dictionary)->void:
	if played.is_empty() or played.get("kind")=="FORFEIT":return
	var maps:=Record.list(played.get("maps"))
	var first:=-1
	for i in maps.size():
		if not maps[i] is Dictionary:continue
		if first<0:first=i
		if _has_board(maps[i]):first=i;break
	if first<0:
		if played.get("kind")=="PLAYED":Sheet.note(ui,parent,"В записи нет таблицы игроков.")
		return
	var b:=Sheet.action(ui,parent,"Статистика карт  ↗" if maps.size()>1 else "Статистика  ↗",_open.bind(ui,event,played,first),Sheet.TEAL,-1,true)
	b.name="OpenCircuitMapStats"
	b.disabled=Sheet.locked(ui)
	b.tooltip_text="Дождись завершения текущего действия" if b.disabled else "Команды, игроки и сохранённая статистика карт"

static func _open(ui,event:Dictionary,played:Dictionary,index:int)->void:
	if Sheet.locked(ui) or ui.get_node_or_null("OpenCircuitScore")!=null or Record.at(Record.list(played.get("maps")),index).is_empty():return
	var report:=Report.new()
	report.setup(ui,event,played,index)

static func open_team(ui,event:Dictionary,team_index:int,played:Dictionary={})->void:
	if Sheet.locked(ui) or ui.get_node_or_null("OpenCircuitScore")!=null or slot(event,team_index).is_empty():return
	var report:=Report.new()
	report.setup(ui,event,played,0,team_index)
