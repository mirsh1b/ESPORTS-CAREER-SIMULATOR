extends RefCounted
## An amateur series repeats. Only an exact, still-published edition may receive a LINK deep link.
const Format=preload("res://scripts/amateur_format.gd")
const Dates=preload("res://scripts/career_dates.gd")

static func edition_ref(e:Dictionary)->Dictionary:
	var raw:Variant=e.get("start")
	if not (raw is int or raw is float) or not is_finite(float(raw)) or raw<1 or floorf(float(raw))!=raw:return {}
	var title:Variant=e.get("name","")
	if not title is String or title.strip_edges().is_empty():return {}
	return {"start":int(raw),"name":title}

static func _insert(index:Dictionary,event:Dictionary,origin:String)->void:
	var id:=edition_ref(event)
	if id.is_empty():return
	var key:=int(id.start)
	if index.has(key):
		# Prioritise the authoritative stored receipt over its old live/preview copy.
		# Two saved receipts for the same Open slot are ambiguous; never guess.
		if origin==index[key].origin:index[key].ambiguous=true
		return
	index[key]={"ref":id,"event":event,"origin":origin,"ambiguous":false}

static func published(c:Dictionary)->Dictionary:
	var circuit:Dictionary=c.get("pro_career",{}).get("amateur_circuit",{})
	var index:Dictionary={}
	for row in circuit.get("archive",[]):
		if row is Dictionary:_insert(index,row,"archive")
	var live:Variant=circuit.get("event",{})
	if live is Dictionary:_insert(index,live,"active")
	for day in Format.upcoming(c):_insert(index,Format.edition(day),"preview")
	return index

static func exact(index:Dictionary,ref:Dictionary)->Dictionary:
	var id:=edition_ref(ref)
	if id.is_empty():return {}
	var entry:Dictionary=index.get(id.start,{})
	if entry.is_empty() or entry.ambiguous or entry.ref!=id:return {}
	return entry

static func _words(t:String)->String:return " ".join(t.split(" ",false))

static func _legacy(text:String,msg:Dictionary,e:Dictionary)->bool:
	var n:=str(e.name)
	var first:=Dates.date_text(int(e.start))
	var last_day:=Format.final_day(e)
	var last:=Dates.date_text(last_day)
	for lead in ["Подал заявку на ","Идём на ","Я уже подал заявку. Без голосования, явка обязательна. "]:
		if text.begins_with(lead+n+" · "+first+" в 18:00."):return true
	if text.begins_with("Пропускаем "+n+" ("+first+")."):return true
	for lead in ["Мы в сетке "+n+"! ","Вышли в финал "+n+"! ","Через час играем! "+n+" · "]:
		if not text.begins_with(lead):continue
		var fixture:=text.trim_prefix(lead)
		if fixture.begins_with("Полуфинал BO1 · "+first+" 18:00 · "):return true
		for bo in [1,3]:
			if fixture.begins_with("Финал BO%d · %s 18:00 · "%[bo,last]):return true
	if text=="Выбыли из "+n+". Финал "+last+" пройдёт без нас.":return true
	if text.begins_with(n+" · ") and text.ends_with("Заявку отправил, держите "+first+" свободным."):return true
	# Only the fixed final-result / registration-close templates can be dated by the post itself.
	var stamp:Variant=msg.get("at")
	if not (stamp is int or stamp is float) or not is_finite(float(stamp)) or float(stamp)<0:return false
	var posted:=floori(float(stamp)/1440.0)+1
	if posted==last_day and (text=="Победа в "+n+"!" or text.begins_with("Победа в "+n+"! Твои призовые — ") or text=="Финал "+n+" завершён." or text.begins_with("Финал "+n+" завершён. Твои призовые — ")):return true
	return posted+1==int(e.start) and posmod(int(stamp),1440)==Format.CLOSE and (text=="На "+n+" не все успели проголосовать. Пропускаем." or text=="Заявку на "+n+" не подтвердили. Проверьте допуск пятёрки и набор соперников.")

static func from_message(index:Dictionary,msg:Dictionary)->Dictionary:
	if msg.get("event","")!="MIX_CUP":return {}
	var text:=str(msg.get("text",msg.get("ru","")))
	if msg.has("mix_cup_ref"):
		if not msg.mix_cup_ref is Dictionary:return {}
		var entry:=exact(index,msg.mix_cup_ref)
		if entry.is_empty() or not text.contains(str(entry.ref.name)):return {}
		# An explicit date in the authored template must not contradict its metadata.
		# This protects mixed-version or malformed rows which name a repeating cup.
		var normalized:=_words(text)
		for prefix in ["Подал заявку на ","Идём на ","Я уже подал заявку. ","Пропускаем ","Мы в сетке ","Вышли в финал ","Через час играем! ","Выбыли из "]:
			if normalized.begins_with(prefix) and not _legacy(normalized,msg,entry.event):return {}
		return entry.ref
	var cand:Dictionary={}
	var normalized:=_words(text)
	for row:Dictionary in index.values():
		if not text.contains(str(row.ref.name)) or not _legacy(normalized,msg,row.event):continue
		if row.ambiguous or not cand.is_empty():return {}
		cand=row.ref
	return cand
