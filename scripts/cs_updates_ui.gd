extends RefCounted

const Meta = preload("res://scripts/cs_meta.gd")
const UI = preload("res://scripts/interface_ui.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const K = preload("res://scripts/cs_updates_kit.gd")

const GROUP := {"weapon":"Оружие","map_ct":"Карты","tactic":"Тактики"}
const WEAPON := {"PISTOL":"Пистолеты","SMG":"Пистолеты-пулемёты","RIFLE":"Винтовки","AWP":"AWP"}
const TACTIC := {"BALANCED":"Сбалансированная игра","FAST":"Быстрые выходы","DEFAULT":"Позиционная игра"}
const BASE := {"serial":0,"day":1,"kind":"BASE","changes":[]}

# These three formatters are also used by personal_news.gd.
static func version(serial: int) -> String:
	return "%d.%02d" % [1+floori(float(serial)/100.0),serial%100]

static func title(_ui,kind:String)->String:
	match kind:
		"MAJOR": return "Крупный патч"
		"HOTFIX": return "Хотфикс"
		"BASE": return "Стартовая версия"
		_: return "Баланс"

static func key_name(_ui,group:String,key:String)->String:
	if group=="weapon": return WEAPON.get(key,key)
	if group=="map_ct": return key.capitalize()+" · CT"
	return TACTIC.get(key,key)

static func description(change:Dictionary)->String:
	var up:=int(change.delta)>0
	match change.group:
		"map_ct": return "Сторона защиты стала сильнее." if up else "Сторона защиты стала слабее."
		"weapon": return "Эффективность в дуэлях выросла." if up else "Эффективность в дуэлях снизилась."
	var phase: String={"FAST":"в начале раунда","DEFAULT":"в конце раунда"}.get(change.key,"в раунде")
	return ("Тактика стала сильнее " if up else "Тактика стала слабее ")+phase+"."

# Reuse the route owned by the browser. No new career fields or timers.
static func build(ui)->void:
	var day:=int(ui.career.get("day",1))
	ui.set_meta("cs_updates_day",day)
	var history:=Meta.timeline(day)
	history.push_front(BASE)
	history.reverse()
	var latest:int=history[0].serial
	var chosen:=latest if int(ui.cs_update_serial)<0 else mini(latest,int(ui.cs_update_serial))
	var area:Vector2=UI.workspace_size(ui) if is_instance_valid(ui.get("page_scroll")) else ui.get_viewport_rect().size-Vector2(40,100)
	var compact:=area.y<1010 or area.x<1560
	var stacked:=area.x<1120
	var wrap:=K.plate(ui.page_container,K.BG,K.CLEAR,12 if compact else 24,10 if compact else 18,0)
	wrap.name="CSUpdateLedger"
	wrap.custom_minimum_size.y=maxf(0,area.y-6)
	var root:=K.box(wrap,10 if compact else 18)
	_header(ui,root,history[0],compact,stacked)
	K.line(root)
	if ui.cs_update_tab=="META":
		_meta(ui,root,history,chosen,compact,stacked)
	else:
		var main:=K.box(root,12 if compact else 22,not stacked)
		main.size_flags_vertical=K.FILL
		var archive:=K.plate(main,K.PANEL,K.LINE,12 if compact else 20,12 if compact else 18)
		if not stacked:
			archive.custom_minimum_size.x=282 if compact else 392
			archive.size_flags_horizontal=Control.SIZE_FILL
		_archive(ui,K.box(archive,7 if compact else 12),history,chosen,compact,stacked)
		var detail:=K.box(main,9 if compact else 16)
		detail.name="CSReleaseDetail"
		_notes(ui,detail,history,chosen,compact,stacked)
		if stacked: main.move_child(archive,-1)
	K.line(root)
	var footer:=K.row(root,16)
	K.text(footer,"МАТЧИ 5×5",14 if compact else 16,K.OLIVE,true)
	K.text(footer,"Новые матчи идут на текущей версии. Уже начатые доигрываются на прежней.",14 if compact else 17,K.MUTED,false,-1)

static func _header(ui,parent:Control,current:Dictionary,compact:bool,stacked:bool)->void:
	var header:=K.row(parent,14 if compact else 22)
	K.mark(header,"brand",K.GOLD,37 if compact else 50)
	K.text(header,"Обновления",24 if compact else 32,K.LIGHT,true)
	var tabs:=K.row(parent if stacked else header,6)
	if not stacked:
		tabs.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		tabs.size_flags_vertical=K.CENTER
	for data in [["NOTES","CSNotes","Патчноуты"],["META","CSCurrentMeta","Текущая мета"]]:
		var selected:bool=ui.cs_update_tab==data[0]
		var b:=K.action(tabs,data[2],data[1],Callable(ui,"_select_cs_update").bind(data[0],int(ui.cs_update_serial)),16 if compact else 19)
		if stacked: b.size_flags_horizontal=K.FILL
		b.add_theme_stylebox_override("normal",K.skin(Color("#3a3021") if selected else K.CLEAR,K.GOLD if selected else K.CLEAR,6,20,7))
		b.add_theme_color_override("font_color",K.GOLD if selected else K.MUTED)
	K.space(header)
	K.text(header,"СЕЙЧАС",14 if compact else 17,K.OLIVE,true)
	var live:=K.text(header,version(current.serial),24 if compact else 32,K.OLIVE,true)
	live.name="CSMetaVersion"
	if not stacked:
		K.line(header,true)
		K.text(header,"с "+Calendar.date_text(current.day),16 if compact else 19,K.MUTED)

static func _archive(ui,parent:Control,history:Array,selected:int,compact:bool,stacked:bool)->void:
	var serial:int=history[0].serial
	var per_page:=4 if compact else 5
	var page:=floori(float(serial-selected)/per_page)
	var first:int=page*per_page
	var last:=mini(first+per_page,history.size())
	var head:=K.row(parent)
	K.text(head,"История версий",18 if compact else 23,K.LIGHT,true)
	K.space(head)
	if selected==serial:
		K.badge(head,str(history.size()),K.MUTED,14 if compact else 17)
	else:
		var latest:=K.action(head,"↑ "+version(serial),"CSLatest",Callable(ui,"_select_cs_update").bind("NOTES",-1),14 if compact else 16)
		latest.tooltip_text="К действующей версии "+version(serial)
		latest.add_theme_color_override("font_color",K.OLIVE)
		latest.add_theme_stylebox_override("normal",K.skin(K.RAISED,K.CLEAR,5,8,2))
	for i in range(first,last):
		var release:Dictionary=history[i]
		var n:=int(release.serial)
		var live:=n==serial
		var active:=n==selected
		var pick:=K.action(parent,"","CSRelease_%d"%n,Callable(ui,"_select_cs_update").bind("NOTES",-1 if live else n))
		pick.size_flags_horizontal=K.FILL
		pick.custom_minimum_size.y=65 if compact else 95
		var caption:=title(ui,release.kind)
		var date:=Calendar.date_text(release.day)
		pick.tooltip_text="%s · %s · %s"%[version(n),caption,date]
		pick.accessibility_name=pick.tooltip_text
		var skin:=K.skin(Color("#3b3222") if active else K.BG,K.GOLD if active else K.LINE,6)
		skin.border_width_left=4 if active else 1
		pick.add_theme_stylebox_override("normal",skin)
		var body:=K.box(pick,2 if compact else 7)
		body.mouse_filter=Control.MOUSE_FILTER_IGNORE
		body.alignment=BoxContainer.ALIGNMENT_CENTER
		body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		body.offset_left=12 if compact else 18
		body.offset_right=-body.offset_left
		var top:=K.row(body,6)
		top.mouse_filter=Control.MOUSE_FILTER_IGNORE
		K.text(top,version(n),21 if compact else 28,K.GOLD if active else K.LIGHT,true)
		K.space(top)
		if live: K.text(top,"В ИГРЕ",13 if compact else 15,K.OLIVE,true,0,K.RIGHT)
		elif release.changes.size()==1:
			var change:Dictionary=release.changes[0]
			K.text(top,GROUP[change.group],13 if compact else 15,K.MUTED)
			K.text(top,"%+.1f"%(change.delta*0.5),14 if compact else 16,K.tone(change.delta),true)
		elif not release.changes.is_empty():
			var ups:=0
			for c in release.changes:
				if c.delta>0: ups+=1
			K.text(top,"↑ "+str(ups),14 if compact else 16,K.UP,true)
			K.text(top,"↓ "+str(release.changes.size()-ups),14 if compact else 16,K.DOWN,true)
		var tail:=K.row(body,5)
		tail.mouse_filter=Control.MOUSE_FILTER_IGNORE
		K.text(tail,caption,14 if compact else 17)
		K.space(tail)
		K.text(tail,date,13 if compact else 16,K.MUTED)
		UI.fit_anchored_button(pick,body,Vector2(2*body.offset_left,10),true)
	var nav:=K.row(parent,6)
	nav.visible=history.size()>per_page
	var previous:=K.action(nav,"←","CSArchivePrev",Callable(ui,"_select_cs_update").bind("NOTES",-1 if page<=1 else serial-first+per_page),16 if compact else 20)
	previous.disabled=page==0
	previous.tooltip_text="Более новые версии"
	K.text(nav,"%d  /  %d"%[page+1,ceili(float(history.size())/per_page)],15 if compact else 17,K.MUTED,true,-1,K.MID)
	var next:=K.action(nav,"→","CSArchiveNext",Callable(ui,"_select_cs_update").bind("NOTES",maxi(0,serial-last)),16 if compact else 20)
	next.disabled=last>=history.size()
	next.tooltip_text="Более ранние версии"
	if history.size()==1:
		K.text(parent,"Новые версии появятся по ходу карьеры.",15 if compact else 18,K.MUTED,false,-1)
	if stacked: return
	if history.size()==1 and not compact:
		K.space(parent)
		K.line(parent)
		K.text(parent,"Что меняют патчи",19,K.OLIVE,true)
		var focus:={"weapon":"Группы оружия","map_ct":"Сила защиты на картах","tactic":"Тактики по фазам раунда"}
		for group in Meta.GROUPS:
			var row:=K.row(parent,9)
			K.mark(row,group,K.GOLD,22)
			K.text(row,focus[group],17,K.LIGHT,false,-1)
			K.text(row,str(Meta.KEYS[group].size()),19,K.GOLD,true)
	K.space(parent)
	if not compact or history.size()==1:
		K.line(parent)
		K.text(parent,"Как читать значения",16 if compact else 19,K.OLIVE,true)
		K.text(parent,"Ноль означает стартовый баланс. Плюс усиливает параметр, минус ослабляет. Это единицы силы, а не проценты.",15 if compact else 17,K.MUTED,false,-1)

static func _notes(ui,parent:Control,history:Array,chosen:int,compact:bool,stacked:bool)->void:
	var index:=history.size()-1-chosen
	var release:Dictionary=history[index]
	var baseline:=chosen==0
	var active:=index==0
	var changes:Dictionary={}
	for change in release.changes: changes[change.group]=change
	var hero:=K.plate(parent,K.PANEL,K.CLEAR,0,0,0)
	hero.custom_minimum_size.y=94 if compact else 156
	var photo:String=changes.get("map_ct",{}).get("key",Meta.KEYS.map_ct[release.serial%Meta.KEYS.map_ct.size()])
	K.photo(hero,photo,true)
	var field:=K.plate(hero,K.CLEAR,K.CLEAR,16 if compact else 27,8 if compact else 16)
	var head:=K.box(field,10,not stacked)
	var info:=K.box(head,5 if compact else 9)
	info.alignment=BoxContainer.ALIGNMENT_CENTER
	var top:=K.row(info,12)
	K.text(top,"ВЕРСИЯ "+version(release.serial),14 if compact else 17,K.GOLD,true)
	K.text(top,Calendar.date_text(release.day),14 if compact else 17,K.LIGHT)
	if not active:
		K.badge(top,"АРХИВ",K.MUTED,13 if compact else 14)
	elif not baseline:
		K.badge(top,"ИЗМЕНЕНИЙ: %d"%release.changes.size(),K.OLIVE,13 if compact else 14)
	var caption:="Стартовый баланс" if baseline else title(ui,release.kind)
	if changes.size()==1: caption+=" · "+str(GROUP[release.changes[0].group])
	K.text(info,caption,28 if compact else 40,K.LIGHT,true)
	var go:=K.action(head,"Текущая мета   →" if active else "Сравнить с текущей   →","CSViewMeta",Callable(ui,"_select_cs_update").bind("META",int(ui.cs_update_serial)),16 if compact else 19,true)
	go.custom_minimum_size.y=40 if compact else 52
	if baseline: _baseline(ui,parent,compact,stacked)
	else: _changes(ui,parent,history,index,changes,compact,stacked)
	var shown:=Meta.baseline() if baseline else Meta.snapshot(int(release.day))
	_maps(parent,shown,changes.get("map_ct",{}),compact,stacked)

static func _baseline(ui,parent:Control,compact:bool,stacked:bool)->void:
	var pair:=K.box(parent,10 if compact else 16,not stacked)
	pair.size_flags_vertical=K.FILL
	for group in ["weapon","tactic"]:
		var panel:=K.plate(pair,K.PANEL,K.LINE,14 if compact else 23,10 if compact else 18)
		var block:=K.box(panel,5 if compact else 11)
		var title_row:=K.row(block,10)
		K.mark(title_row,group,K.GOLD,22 if compact else 29)
		K.text(title_row,GROUP[group],18 if compact else 23,K.LIGHT,true)
		K.space(title_row)
		K.text(title_row,"Поправка",14 if compact else 16,K.MUTED)
		var phases:={"FAST":"Начало","DEFAULT":"Конец","BALANCED":"Весь раунд"}
		for key in Meta.KEYS[group]:
			K.line(block)
			var line:=K.row(block,14)
			line.size_flags_vertical=K.FILL
			K.text(line,key_name(ui,group,key),16 if compact else 20,K.LIGHT,false,-1)
			if not compact and group=="tactic":
				K.badge(line,phases[key],K.MUTED,15)
			K.text(line,"0.0",17 if compact else 21,K.MUTED,true,52,K.RIGHT)
		if group=="tactic":
			K.line(block)
			var note:=K.text(block,"На старте карьеры все поправки равны нулю.",14 if compact else 17,K.OLIVE,false,-1)
			note.size_flags_vertical=K.FILL

# When a small patch leaves a category untouched, show the previous real
# change, never the state of a release newer than the one being viewed.
static func _last_change(ui,history:Array,index:int,group:String)->String:
	for i in range(index+1,history.size()):
		for change in history[i].changes:
			if change.group==group:
				return "Последняя правка в %s: %s (%+.1f)"%[version(history[i].serial),key_name(ui,group,change.key),change.delta*0.5]
	return "Без правок с начала карьеры."

static func _changes(ui,parent:Control,history:Array,index:int,changes:Dictionary,compact:bool,stacked:bool)->void:
	var release:Dictionary=history[index]
	var panel:=K.plate(parent,K.PANEL,K.LINE,16 if compact else 24,8 if compact else 16)
	panel.size_flags_vertical=K.FILL
	var log:=K.box(panel,4 if compact else 9)
	var header:=K.row(log,12)
	var col:=78 if compact else 124
	var badge_width:=96 if compact else 138
	K.text(header,"Что изменилось с "+version(release.serial-1),17 if compact else 23,K.LIGHT,true,-1)
	var graph_width:=192 if compact else 390
	if not stacked:
		K.text(header,"○  До патча    /    Сдвиг от 1.00" if not compact else "○  До патча",14 if compact else 16,K.GOLD,false,graph_width,K.MID)
	for value in ["Было","Стало","Разница"]:
		K.text(header,value,14 if compact else 17,K.MUTED,true,badge_width if value=="Разница" else col,K.MID)
	# A hotfix must lead with the actual change, not two unchanged groups.
	var order:=changes.keys()
	for group in Meta.GROUPS:
		if not changes.has(group): order.append(group)
	for group in order:
		K.line(log)
		var line:=K.row(log,12)
		line.size_flags_vertical=K.FILL
		K.mark(line,group,K.GOLD if changes.has(group) else K.MUTED,24 if compact else 34)
		var note:=K.box(line,1 if compact else 4)
		note.alignment=BoxContainer.ALIGNMENT_CENTER
		if not changes.has(group):
			K.text(note,GROUP[group],16 if compact else 20,K.MUTED,true,-1)
			if not stacked: K.text(note,_last_change(ui,history,index,group),14 if compact else 17,K.MUTED,false,-1)
			K.text(line,"Без изменений",15 if compact else 18,K.MUTED)
			continue
		var change:Dictionary=changes[group]
		var key:=key_name(ui,group,change.key)
		K.text(note,key,17 if compact else 22,K.LIGHT,true,-1)
		K.text(note,description(change),14 if compact else 17,K.MUTED,false,-1)
		var delta:=float(change.delta)*0.5
		if not stacked:
			var chart:=K.Band.new(change.after*0.5,change.before*0.5,Meta.LIMITS[group]*0.5)
			chart.custom_minimum_size.x=graph_width
			chart.size_flags_horizontal=Control.SIZE_FILL
			chart.size_flags_vertical=K.CENTER
			line.add_child(chart)
		K.text(line,"%+.1f"%(float(change.before)*0.5),17 if compact else 23,K.MUTED,false,col,K.MID)
		K.text(line,"%+.1f"%(float(change.after)*0.5),18 if compact else 24,K.LIGHT,true,col,K.MID)
		var diff:=K.badge(line,"%+.1f"%delta,K.tone(delta),18 if compact else 23,badge_width)
		diff.name="CSChange_"+group+"_"+change.key
		diff.accessibility_name=key+" · изменение в единицах силы"

static func _maps(parent:Control,snapshot:Dictionary,changed:Dictionary,compact:bool,stacked:bool)->void:
	var head:=K.row(parent,10)
	K.mark(head,"map_ct",K.GOLD,22 if compact else 27)
	K.text(head,"Карты · "+version(snapshot.serial),18 if compact else 22,K.LIGHT,true)
	K.space(head)
	K.text(head,"Поправка для защиты (CT)",14 if compact else 17,K.MUTED)
	var gallery:=GridContainer.new()
	gallery.columns=3 if stacked else Meta.KEYS.map_ct.size()
	gallery.add_theme_constant_override("h_separation",8 if compact else 14)
	gallery.add_theme_constant_override("v_separation",8)
	parent.add_child(gallery)
	for key in Meta.KEYS.map_ct:
		var featured:bool=changed.get("key","")==key
		var tile:=K.plate(gallery,K.BG,K.GOLD if featured else K.CLEAR,2 if featured else 0,2 if featured else 0,0)
		tile.custom_minimum_size.y=94 if compact else 195
		K.photo(tile,key)
		var shade:=K.plate(tile,K.CLEAR,K.CLEAR,9 if compact else 16,7 if compact else 14)
		var details:=K.box(shade,4)
		if featured:
			var flag:=K.row(details)
			var label:=K.badge(flag,"ИЗМЕНЕНО",K.GOLD,13)
			label.get_parent().add_theme_stylebox_override("panel",K.skin(K.BG,K.CLEAR,4,8,4))
		K.space(details)
		var caption:=K.row(details,5)
		var value:=Meta.offset(snapshot,"map_ct",key)
		K.text(caption,key.capitalize(),16 if compact else 22,K.LIGHT,true)
		K.space(caption)
		K.text(caption,"%+.1f"%value if value!=0 else "0.0",16 if compact else 21,K.tone(value),true)

# Only the comparison column follows the selected archive entry. The main
# values always come from the release active on the current career day.
static func _meta(ui,parent:Control,history:Array,chosen:int,compact:bool,stacked:bool)->void:
	var latest:int=history[0].serial
	var compare:=maxi(0,latest-1) if chosen==latest else chosen
	var current:=Meta.snapshot(int(history[0].day))
	var reference:=Meta.snapshot(int(history[latest-compare].day))
	var up:=0
	var down:=0
	for group in Meta.GROUPS:
		for key in Meta.KEYS[group]:
			var change:=Meta.offset(current,group,key)-Meta.offset(reference,group,key)
			if change>0: up+=1
			elif change<0: down+=1
	var band:=K.plate(parent,K.PANEL,K.LINE,16 if compact else 24,10 if compact else 19)
	var head:=K.box(band,12 if compact else 25,not stacked)
	K.text(head,"Баланс "+version(latest),22 if compact else 30,K.LIGHT,true)
	if latest>0:
		K.badge(head,"Усилено: %d"%up,K.UP,14 if compact else 17)
		K.badge(head,"Ослаблено: %d"%down,K.DOWN,14 if compact else 17)
		K.space(head)
		if latest>1 and not compact:
			var start:=compare!=0
			var quick:=K.action(head,"От старта" if start else "За последний патч","CSCompareQuick",Callable(ui,"_select_cs_update").bind("META",0 if start else -1),16)
			quick.tooltip_text="Сравнить с версией "+version(0 if start else latest-1)
		K.text(head,"Сравнить с",15 if compact else 18,K.MUTED)
		var picker:=OptionButton.new()
		picker.name="CSCompare"
		picker.tooltip_text="Выбери более раннюю версию. Её патчноуты откроются на соседней вкладке."
		K.decorate(picker,15 if compact else 18)
		var popup:=picker.get_popup()
		popup.add_theme_stylebox_override("panel",K.skin(K.PANEL,K.LINE,6,8,7))
		popup.add_theme_stylebox_override("hover",K.skin(K.RAISED,K.GOLD,4,8,5))
		popup.add_theme_color_override("font_color",K.LIGHT)
		popup.add_theme_color_override("font_hover_color",K.GOLD)
		popup.add_theme_constant_override("v_separation",10)
		popup.add_theme_font_override("font",K.REG)
		popup.add_theme_font_size_override("font_size",15 if compact else 18)
		for i in range(1,history.size()):
			var entry:Dictionary=history[i]
			picker.add_item(version(entry.serial)+"   /   "+Calendar.date_text(entry.day),entry.serial)
		picker.select(latest-compare-1)
		picker.item_selected.connect(_select_comparison.bind(ui,picker,picker.selected))
		picker.custom_minimum_size.x=238 if compact else 290
		head.add_child(picker)
	else:
		K.text(head,"Стартовая версия. Сравнение станет доступно после первого обновления.",15 if compact else 18,K.OLIVE,false,-1)
	var groups:=K.box(parent,10 if compact else 18,not stacked)
	groups.size_flags_vertical=K.FILL
	for group in Meta.GROUPS:
		_group(ui,groups,group,current,reference,compact)
	var legend:=K.box(parent,10 if compact else 26,not stacked)
	K.text(legend,"Центр шкалы: 0",15 if compact else 18,K.LIGHT,true)
	if latest>0:
		K.text(legend,"○  Версия "+version(compare),15 if compact else 18,K.GOLD,true)
	K.text(legend,"Шкала показывает отклонение от 1.00 в единицах силы, а не процентах. Для карт учитывается сторона CT.",14 if compact else 17,K.MUTED,false,-1)

static func _select_comparison(index:int,ui,picker:OptionButton,original:int)->void:
	var requested:=picker.get_item_id(index)
	# If the session is busy, the route guard will decline the transition.
	# In that case the caption must still describe the numbers on the page.
	picker.select(original)
	ui._select_cs_update("META",requested)

static func _group(ui,parent:Control,group:String,current:Dictionary,reference:Dictionary,compact:bool)->void:
	var has_reference:bool=current.serial>0
	var panel:=K.plate(parent,K.PANEL,K.LINE,13 if compact else 22,11 if compact else 20)
	var card:=K.box(panel,6 if compact else 12)
	var title_row:=K.row(card,9)
	K.mark(title_row,group,K.GOLD,22 if compact else 30)
	K.text(title_row,"Карты · CT" if group=="map_ct" else GROUP[group],18 if compact else 24,K.LIGHT,true)
	K.space(title_row)
	var limit:=float(Meta.LIMITS[group])*0.5
	K.text(title_row,"Шкала ±%.1f"%limit,14 if compact else 16,K.MUTED)
	var head:=K.row(card,5)
	var value_width:=60 if compact else 88
	var diff_width:=76 if compact else 102
	K.text(head,"Параметр",14 if compact else 17,K.MUTED,true,-1)
	K.text(head,"Сейчас",14 if compact else 17,K.MUTED,true,value_width,K.MID)
	if has_reference: K.text(head,"Разница",14 if compact else 17,K.MUTED,true,diff_width,K.MID)
	for key in Meta.KEYS[group]:
		K.line(card)
		var data:=K.box(card,4 if compact else 9)
		data.alignment=BoxContainer.ALIGNMENT_CENTER
		data.size_flags_vertical=K.FILL
		var line:=K.row(data,5)
		var name:String=key.capitalize() if group=="map_ct" else key_name(ui,group,key)
		if group=="map_ct":
			var thumbnail:=K.plate(line,K.BG,K.CLEAR,0,0,0)
			thumbnail.size_flags_horizontal=Control.SIZE_FILL
			thumbnail.size_flags_vertical=K.CENTER
			thumbnail.custom_minimum_size=Vector2(52,30) if compact else Vector2(90,49)
			K.photo(thumbnail,key,false,true)
		K.text(line,name,16 if compact else 21,K.LIGHT,true,-1)
		var value:=Meta.offset(current,group,key)
		var before:=Meta.offset(reference,group,key)
		var delta:=value-before
		var now:=K.text(line,"%+.1f"%value,17 if compact else 23,K.tone(value),true,value_width,K.MID)
		now.name="CSMeta_"+group+"_"+key
		if has_reference:
			var change:=K.badge(line,"%+.1f"%delta if delta!=0 else "0.0",K.tone(delta),15 if compact else 19,diff_width)
			change.name="CSCompare_"+group+"_"+key
			var hint:="Было в %s: %+.1f. Сейчас: %+.1f."%[version(reference.serial),before,value]
			change.get_parent().tooltip_text=hint
			change.get_parent().mouse_filter=Control.MOUSE_FILTER_PASS
		data.add_child(K.Band.new(value,before,limit))
