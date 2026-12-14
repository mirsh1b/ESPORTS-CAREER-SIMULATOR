extends RefCounted

## Profile-only time range. Career day 1 is the epoch; both endpoints are
## inclusive. Dated legacy maps use their recorded day, not an invented hour.
const Dates=preload("res://scripts/career_dates.gd")
const Calendar=preload("res://scripts/career_calendar.gd")
const Meta=preload("res://scripts/hltv_statistics/map_meta.gd")
const Stats=preload("res://scripts/pro_stats.gd")
const Sheet=preload("res://scripts/hltv_statistics/profile_sheet.gd")
const K=preload("res://scripts/hltv_teams/kit.gd")

static func read_date(value:String,today:int)->int:
	var parts:=value.strip_edges().split(".")
	if parts.size()!=3: return 0
	if parts[0].length()>2 or parts[1].length()>2 or parts[2].length()!=4: return 0
	for part in parts:
		if not part.is_valid_int() or part.begins_with("+") or part.begins_with("-"): return 0
	var day:=int(parts[0])
	var month:=int(parts[1])
	var year:=int(parts[2])
	if day<1 or day>31 or month<1 or month>12 or year<2026: return 0
	var stamp:=Time.get_unix_time_from_datetime_dict({"year":year,"month":month,"day":1,"hour":0,"minute":0,"second":0})
	var index:=floori(float(stamp-Dates.EPOCH)/86400.0)+day
	if index<1 or index>today: return 0
	var actual:=Dates.date(index)
	return index if int(actual.day)==day and int(actual.month)==month and int(actual.year)==year else 0

static func bounds(opts:Dictionary,today:int,latest:int=0)->Vector2i:
	var days:=int(opts.get("history_days",0))
	if days<0:
		var first:=clampi(int(opts.get("history_start",1)),1,today)
		var last:=clampi(int(opts.get("history_end",today)),first,today)
		return Vector2i(first,last)
	# All archived maps remain available even if an imported snapshot has
	# a newer last result than its saved clock. Presets still use today.
	if days==0: return Vector2i(1,maxi(today,latest))
	return Vector2i(maxi(1,today-days+1),today)

static func interval(span:Vector2i)->String:
	var first:=Calendar.date_text(span.x)
	return first if span.x==span.y else first+" – "+Calendar.date_text(span.y)

static func timeline(cache:Dictionary,id:String)->Array:
	# Bounded to the most recently viewed player in the validated archive
	# revision. Date filters never re-walk the other nine rows of each map.
	if cache.get("timeline_player","")!=id or not cache.has("timeline"):
		var played:=Stats.player_maps(cache.valid,id,"",false)
		played.sort_custom(func(a,b):return Meta.latest_first(a.match,b.match))
		cache.timeline=played
		cache.timeline_player=id
	return cache.timeline

# timeline() is newest-first, including the recorded completion day of
# clocked maps. Find the inclusive period without revisiting older pages.
static func _day_boundary(entries: Array,day: int,skip_same_day: bool) -> int:
	var low:=0
	var high:=entries.size()
	while low<high:
		var mid:=(low+high) >> 1
		var date:=Meta.end_day(entries[mid].match)
		if date>day or (skip_same_day and date==day): low=mid+1
		else: high=mid
	return low

static func window(entries:Array,span:Vector2i,dossier:Dictionary)->Array:
	var result:=[]
	var first:=_day_boundary(entries,span.y,false)
	var last:=_day_boundary(entries,span.x,true)
	for i in range(first,last):
		var item: Dictionary=entries[i]
		result.append(item)
		if dossier.is_empty(): continue
		dossier.maps+=1
		var tier:=Meta.tier(item.match)
		if dossier.tiers.has(tier): dossier.tiers[tier]+=1
		if item.match.get("person_evidence_version")==1: dossier.verified_maps+=1
		else: dossier.legacy_maps+=1
	return result

static func _input(parent:Control,key:String,day:int)->LineEdit:
	var box:=LineEdit.new()
	box.name=key
	box.text=Calendar.date_text(day)
	box.placeholder_text="ДД.ММ.ГГГГ"
	box.tooltip_text="Дата в карьере в формате ДД.ММ.ГГГГ"
	box.custom_minimum_size=Vector2(174,41)
	box.alignment=HORIZONTAL_ALIGNMENT_CENTER
	box.add_theme_font_override("font",K.REG)
	box.add_theme_font_size_override("font_size",18)
	box.add_theme_color_override("font_color",K.WHITE)
	box.add_theme_stylebox_override("normal",K.skin(K.DARK,K.LINE,6))
	box.add_theme_stylebox_override("focus",K.skin(K.HIGH,K.SKY,6))
	parent.add_child(box)
	return box

static func controls(parent:Control,opts:Dictionary,today:int,span:Vector2i,total:int,apply:Callable)->void:
	var bar:=Sheet.card(parent,12)
	bar.name="HLTVProfilePeriod"
	var line:=Sheet.row(bar,10)
	Sheet.text(line,"Период",18,K.INK,true,95)
	var days:=int(opts.get("history_days",0))
	for spec in [[7,"7 дней"],[30,"30 дней"],[90,"90 дней"],[180,"180 дней"],[365,"365 дней"],[0,"Весь архив"]]:
		var button:=Sheet.button(line,spec[1],apply.bind(spec[0],Vector2i.ZERO))
		button.name="ProfilePeriod_"+str(spec[0])
		_style(button,days==spec[0])
	var editor:=Sheet.row(bar,12)
	var custom:=Sheet.button(line,"Свои даты",_toggle.bind(editor))
	custom.name="ProfilePeriod_Custom"
	_style(custom,days<0)
	var label:=Sheet.text(line,"Показатели и история карт    /    "+interval(span),17,K.MUTED,false,-1,K.END)
	label.tooltip_text="Дата окончания карты включительно. Для старых записей без времени берётся дата из архива."
	Sheet.text(line,"Карт: %d"%total,18,K.SKY,true,137,K.END)
	editor.name="ProfilePeriod_Editor"
	editor.visible=days<0
	Sheet.text(editor,"С",17,K.MUTED,true,95)
	var start:=_input(editor,"ProfilePeriod_From",span.x)
	Sheet.text(editor,"по",17,K.MUTED,true)
	var end:=_input(editor,"ProfilePeriod_To",mini(span.y,today))
	var message:=Label.new()
	var confirm:=func():
		var a:=read_date(start.text,today)
		var b:=read_date(end.text,today)
		if a<1 or b<1 or a>b:
			message.text="Начало позже конца периода." if a>0 and b>0 else "Укажи даты с %s по %s в формате ДД.ММ.ГГГГ."%[Calendar.date_text(1),Calendar.date_text(today)]
			message.add_theme_color_override("font_color",K.RED)
			return
		apply.call(-1,Vector2i(a,b))
	var accept:=Sheet.button(editor,"Применить",confirm)
	accept.name="ProfilePeriod_Apply"
	_style(accept,true)
	message.name="ProfilePeriod_Hint"
	message.text="Обе даты включены. Сегодня в карьере: "+Calendar.date_text(today)
	message.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	message.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	message.add_theme_font_override("font",K.REG)
	message.add_theme_font_size_override("font_size",16)
	message.add_theme_color_override("font_color",K.MUTED)
	editor.add_child(message)
	start.text_submitted.connect(func(_value):end.grab_focus();end.select_all())
	end.text_submitted.connect(func(_value):confirm.call())

static func _toggle(editor:Control)->void:
	editor.visible=not editor.visible
	if editor.visible:
		var start:=editor.get_node("ProfilePeriod_From") as LineEdit
		start.grab_focus()
		start.select_all()

static func _style(b:Button,on:bool)->void:
	var style:=K.skin(K.SELECTED if on else K.DARK,K.BLUE if on else K.LINE,7)
	style.content_margin_left=15
	style.content_margin_right=15
	b.add_theme_stylebox_override("normal",style)
	b.add_theme_color_override("font_color",K.WHITE if on else K.MUTED)
	b.set_meta("active",on)
