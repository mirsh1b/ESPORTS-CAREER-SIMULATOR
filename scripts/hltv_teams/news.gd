extends Control
## News is an immutable projection of living_world.events, not a way of
## advancing the clock. Filters and page position belong to the browser only.
const K = preload("res://scripts/hltv_teams/kit.gd")
const Dates = preload("res://scripts/career_calendar.gd")
const UI = preload("res://scripts/interface_ui.gd")
const Names = preload("res://scripts/game_data.gd")
const Roles = preload("res://scripts/role_choice.gd")
const TYPES := {
	"all":["Все события","list",K.SKY],
	"teams":["Команды","shield",K.SKY],
	"moves":["Переходы","market",K.GOLD],
	"career":["Карьера","cup",K.GREEN],
	"social":["Знакомства","team",Color("#c1abff")],
	"other":["Другие события","paper",K.MUTED],
}
const LINKS := [
	[" added "," to friends.","%s и %s стали друзьями."],
	[" removed "," from friends.","%s и %s больше не в друзьях."],
	[" drifted apart from ",".","%s и %s стали реже общаться."],
]
const PAGE_SIZE:=9
var items: Array
var state: Dictionary
var world: Dictionary
var model: Dictionary

func setup(_tier:String,data:Dictionary,view:Dictionary,_route:Callable)->void:
	name="HLTVNews"
	state=view
	model=data
	world=data.source
	items=entries(world.get("events",[]))
	_redraw()

# A team announcement is copied to every member by LivingWorld._note.
# Other messages (e.g. "Joined …") belong to the individual: keep their
# actor, day, timestamp and all additional event fields in the identity.
static func entries(source:Variant)->Array:
	var rows:=[]
	if not source is Array: return rows
	var seen:={}
	var previous:Dictionary={}
	for e in source:
		if not e is Dictionary: continue
		var text:=str(e.get("text","")).strip_edges()
		if text.is_empty(): continue
		var day:=int(e.get("day",0))
		var key:Dictionary=e.duplicate()
		var row:=_entry(text,e)
		if row.has("public"): key.erase("id")
		if day>0 and key in seen: continue
		seen[key]=true
		# Two adjacent, reciprocal records are the same friendship update.
		# An intervening event, another time or the opposite action is not.
		if day>0 and row.has("pair"):
			var stamp:Dictionary=key.duplicate()
			stamp.erase("id")
			stamp.erase("text")
			var mirror:={"stamp":stamp,"pair":row.pair,"action":row.action}
			if previous==mirror:
				previous={}
				continue
			previous={"stamp":stamp,"pair":[row.pair[1],row.pair[0]],"action":row.action}
		else: previous={}
		row.day=day
		rows.append(row)
	return rows

static func _entry(text:String,e:Dictionary)->Dictionary:
	for action in LINKS:
		if text.ends_with(action[1]) and text.contains(action[0]):
			var names:=text.trim_suffix(action[1]).split(action[0],false,1)
			if names.size()==2:
				var pair:=[names[0],names[1]]
				return {"type":"social","title":action[2]%pair,"pair":pair,"action":action[0]}
	if text.begins_with("Joined ") and text.ends_with("."):
		return {"type":"teams","title":"присоединился к "+text.trim_prefix("Joined "),"actor":str(e.get("id",""))}
	if text.ends_with(".") and (text.contains(" formed ") or text.ends_with(" disbanded.")):
		return {"type":"teams","title":UI.event_text(text),"public":true}
	if text.contains(" → ") and text.contains(": "):
		var player:=text.rsplit(": ",true,1)
		var clubs:=player[1].split(" → ")
		if clubs.size()==2:
			return {"type":"moves","title":"%s: %s → %s"%[player[0],Names.club_display_name(clubs[0]),Names.club_display_name(clubs[1])]}
	if text.contains(" switched role to ") and text.ends_with("."):
		var parts:=text.trim_suffix(".").rsplit(" switched role to ",true,1)
		return {"type":"career","title":"%s сменил роль: %s."%[parts[0],Roles.title(parts[1],true)]}
	if text.ends_with(" returned from the injury; recovery continues."):
		return {"type":"career","title":text.trim_suffix(" returned from the injury; recovery continues.")+" вернулся к игре после травмы. Восстановление продолжается."}
	if text.ends_with(" fully recovered from the injury."):
		return {"type":"career","title":text.trim_suffix(" fully recovered from the injury.")+" полностью восстановился после травмы."}
	var title:=UI.event_text(text)
	if text.contains("восстанов") or text.contains("травм") or str(e.get("kind","")) in ["DEBUT","RETIREMENT","PRO_DEBUT","PRO_RETIREMENT","CAREER_RETURN","ELITE","WORLD_CLASS"]:
		return {"type":"career","title":title}
	return {"type":"other","title":title}

func _select(key:String,page:int)->void:
	state["category"]=key
	state["page"]=page
	_redraw()

func _redraw()->void:
	K.wipe(self)
	var key:=str(state.get("category","all"))
	if not TYPES.has(key): key="all"
	var filtered:=[]
	var counts:={"all":items.size()}
	for item in items:
		counts[item.type]=int(counts.get(item.type,0))+1
		if key=="all" or item.type==key: filtered.append(item)
	var last:=maxi(0,ceili(float(filtered.size())/PAGE_SIZE)-1)
	var page:=clampi(int(state.get("page",0)),0,last)
	state.page=page
	var w:=roundf(size.x*0.735)
	var h:=size.y
	var panel:=K.block(self,0,0,w,h,K.CARD,K.LINE,15)
	panel.name="SceneNewsList"
	K.txt(panel,"Лента событий",30,0,w-400,82,28,K.WHITE,true)
	K.txt(panel,"Сначала новые",w-347,0,316,82,18,K.MUTED,false,K.END)
	K.block(panel,1,81,w-2,1,K.LINE)
	var rh:=floorf((h-155)/PAGE_SIZE)
	for i in mini(PAGE_SIZE,filtered.size()-page*PAGE_SIZE):
		var row:Dictionary=filtered[page*PAGE_SIZE+i]
		var y:=82+i*rh
		var category:Array=TYPES[row.type]
		var when:=Dates.date_text(row.day) if row.day>0 else "—"
		K.txt(panel,when,29,y,145,rh,19,K.MUTED)
		var chip:=K.block(panel,184,y+(rh-38)*0.5,203,38,Color(category[2],0.085),K.CLEAR,7)
		K.icon(chip,category[1],11,9,20,category[2])
		K.txt(chip,category[0],41,0,161,38,17,category[2],true)
		var title:String=row.title
		if row.has("actor"):
			var person:Dictionary={} if row.actor.is_empty() else model.person.call(row.actor)
			title=(str(person.name) if person.get("available",false) else "Игрок")+" "+title
		var label:=K.txt(panel,title,417,y,w-442,rh,20,K.WHITE)
		label.mouse_filter=Control.MOUSE_FILTER_PASS
		label.tooltip_text=title
		K.block(panel,25,y+rh-1,w-50,1,K.LINE)
	if filtered.is_empty():
		K.icon(panel,"paper",w*0.5-26,h*0.45-66,52,K.SKY)
		K.txt(panel,"Событий пока нет" if items.is_empty() else "В этой категории пока нет событий",24,h*0.45,w-48,54,24,K.WHITE,true,K.MID)
		K.txt(panel,"Здесь появятся новости игроков и команд." if items.is_empty() else "Выбери другую тему или открой все события.",24,h*0.45+54,w-48,38,19,K.MUTED,false,K.MID)
	var range_label:="Нет записей" if filtered.is_empty() else "%d–%d из %d"%[page*PAGE_SIZE+1,mini(filtered.size(),(page+1)*PAGE_SIZE),filtered.size()]
	K.txt(panel,range_label,30,h-72,300,72,19,K.MUTED)
	if last>0:
		K.txt(panel,"%d / %d"%[page+1,last+1],w-188,h-72,90,72,18,K.WHITE,true,K.MID)
		for step in [-1,1]:
			var right:bool=step>0
			var b:=K.btn(panel,"Следующая страница" if right else "Предыдущая страница",w-78 if right else w-257,h-61,52,48,_select.bind(key,page+step),K.HIGH,K.LINE,9,K.SELECTED)
			b.name="NewsNext" if right else "NewsPrevious"
			b.disabled=page+step<0 or page+step>last
			K.icon(b,"chev" if right else "prev",14,12,24,K.DIM if b.disabled else K.SKY)
	_sidebar(w+24,size.x-w-24,h,key,counts)

func _sidebar(x:float,w:float,h:float,selected:String,counts:Dictionary)->void:
	var top:=roundf(h*0.592)
	var topics:=K.block(self,x,0,w,top,K.CARD,K.LINE,15)
	K.txt(topics,"По темам",26,0,w-52,78,25,K.WHITE,true)
	var rh:=floorf((top-96)/TYPES.size())
	for i in TYPES.size():
		var key:String=TYPES.keys()[i]
		var category:Array=TYPES[key]
		var on:=key==selected
		var b:=K.btn(topics,category[0],14,77+i*rh,w-28,rh-4,_select.bind(key,0),K.SELECTED if on else K.CLEAR,K.CLEAR,10,K.HIGH)
		b.name="NewsFilter_"+key
		K.icon(b,category[1],14,(rh-28)*0.5,24,category[2])
		K.txt(b,category[0],55,0,w-184,rh-4,20,K.WHITE if on else K.INK,on)
		K.txt(b,str(counts.get(key,0)),w-121,0,73,rh-4,20,K.SKY if on else K.MUTED,true,K.END)
	var summary:=K.block(self,x,top+22,w,h-top-22,K.CARD,K.LINE,15)
	K.txt(summary,"С начала карьеры",26,0,w-52,75,24,K.WHITE,true)
	var step:=floorf((h-top-109)/3)
	for i in 3:
		var key:String=["created","disbanded","transfers"][i]
		K.block(summary,23,71+step*i,w-46,1,K.LINE)
		K.txt(summary,["Команд создано","Команд распущено","Подписаний"][i],26,72+i*step,w-157,step,19,K.MUTED)
		K.txt(summary,K.number(world,key),w-137,72+i*step,108,step,24,K.WHITE,true,K.END)
