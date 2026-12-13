extends RefCounted

# Public categories contain distinct questions. Command spellings remain
# searchable as synonyms, not dozens of cards with the same intent.
const Situations = preload("res://scripts/npc_dialogue_situations.gd")
const Connection = preload("res://scripts/link_faceit_connections.gd")
const Moments = preload("res://scripts/dialogue_moments.gd")
const CATEGORIES := [
	["Время и совместная игра","GROUPS",["PLAY","SCHEDULE","REST"]],
	["Знакомство","FRIENDS",["HELLO","OTHER","FRIEND","GOALS"]],
	["Команда и роли","PARTNERS",["TEAM","ROLE","COMMUNICATION","IGL","ENTRY","SUPPORT","LURK","AWP"]],
	["Тренировки","RIVALS",["TRAIN","AIM","MOVEMENT","UTILITY","EQUIPMENT"]],
	["Матчи и разбор","TEAM",["DEMO","FEEDBACK","MAP","CLUTCH","ECONOMY","EVENT"]],
	["Рейтинг и карьера","TEAM",["ELO","RANK","WORK","STUDY","STREAM"]],
	["Отношения","MESSAGES",["PRAISE","CELEBRATE","LOSS","TILT","APOLOGY"]],
	["Связь и ответы","LINK",[]],
]
const TITLES := {
	"HELLO":"Поздороваться","PLAY":"Поговорить об игре","EVENT":"Подготовка к турниру","TRAIN":"План тренировок",
	"PRAISE":"Похвалить","APOLOGY":"Извиниться","TEAM":"Состав и просмотр","ROLE":"Выбор позиции","AWP":"Роль снайпера",
	"AIM":"Форма и аим","UTILITY":"Помощь и ассисты","MOVEMENT":"Мувмент","MAP":"Карты и маппул","DEMO":"Посмотреть демку",
	"IGL":"Капитан и коллы","ECONOMY":"Экономика раунда","CLUTCH":"Концовки и клатчи","TILT":"Справиться с тильтом",
	"ELO":"Прогресс в Elo","RANK":"Место в ладдере","REST":"Перерыв","STREAM":"Игра в эфире","SCHEDULE":"Согласовать время",
	"WORK":"Работа и игры","STUDY":"Учёба и игры","FRIEND":"Узнать друг друга","FEEDBACK":"Попросить отзыв",
	"COMMUNICATION":"Голосовой чат","ENTRY":"Игра энтри","SUPPORT":"Роль саппорта","LURK":"Роль люркера",
	"GOALS":"Цели на сезон","CELEBRATE":"Поддержать","LOSS":"После поражения","EQUIPMENT":"Настройки и девайсы","OTHER":"Задать вопрос",
}
const SYNONYMS := {
	"Пригласить в пати":["го","го фейсит","го фэйсит","го faceit","го кат","го одну","го играть","давай в пати","сыграем","погнали","залетай","инвайт"],
	"Добавить в друзья":["добавь","го в друзья","добавимся","заявка","друг"],
	"Попросить профиль LINK":["скинь линк","дай линк","скинешь линк","покажи линк","скинь link","поделись линком","ссылка"],
	"Попросить профиль FACEIT":["дай фейсит","покажи свой faceit","скинь свой faceit","профиль фейсит","ссылка"],
	"Совместный разбор":["реплей","демо","демка","повтор вдвоём"],"Короткий ответ":["ок","гг","спс","до встречи"],
	"Уточнить":["можно подробнее","почему","расскажи подробнее","а дальше"],"Закрыть вопрос":["отменяю","не отвечай"],
}

static func normalize(value: String) -> String:
	return Situations.normalized_input(value)

static func _add(rows: Array, seen: Dictionary, title: String, phrase: String) -> void:
	var key:=normalize(phrase)
	if key.is_empty() or seen.has(key): return
	seen[key]=true
	rows.append({"title":title,"text":phrase})

# Only two immutable authored catalogs; never cache career or peer data.
static var _base_catalogs: Dictionary={}

static func _base_groups(on_link: bool) -> Array:
	var result: Array=[]
	var seen: Dictionary={}
	for group in CATEGORIES:
		var rows: Array=[]
		for topic in group[2]:
			for phrase in Situations.TOPICS[topic]["ru"]:
				_add(rows,seen,TITLES[topic],phrase)
		result.append({"title":group[0],"icon":group[1],"rows":rows})
	for pair in [
		[0,"Спросить о готовности",["Ты свободен?",Moments.OPTIONS.READY[1]]],
		[0,"Перенести игру",[Moments.OPTIONS.WAIT[1],"Когда будешь свободен?"]],
		[0,"Планы на потом",[Moments.OPTIONS.PLANS[1],"Какие планы на вечер?"]],
		[3,"Предложить разминку",[Moments.OPTIONS.WARMUP[1],"Разомнёмся вместе?"]],
		[3,"До матча",[Moments.OPTIONS.ADVICE[1]]],
		[4,"Совместный разбор",[Moments.OPTIONS.REVIEW[1],"Посмотрим демку?"]],
		[6,"Помириться",[Moments.OPTIONS.PEACE[1]]],
		[7,"Как поддерживать связь",[Moments.OPTIONS.CONTACT[1],"Где лучше договориться об игре?"]],
		[7,"Короткий ответ",["Понял, спасибо!","Договорились.","Удачи!","До связи."]],
	]:
		for phrase in pair[2]: _add(result[pair[0]].rows,seen,pair[1],phrase)
	# Talk about a game on either site. Account actions belong to FACEIT.
	if on_link:
		_add(result[7].rows,seen,"Попросить профиль FACEIT","Скинь свой фейсит")
	else:
		_add(result[7].rows,seen,"Попросить профиль LINK",Connection.FACEIT_REQUEST_TEXT)
		_add(result[7].rows,seen,"Добавить в друзья","Добавимся в друзья?")
		_add(result[0].rows,seen,"Пригласить в пати","Го в пати?")
		_add(result[5].rows,seen,"Текущий Elo","Сколько у тебя Elo?")
		_add(result[5].rows,seen,"Матчи на аккаунте","Сколько у тебя матчей?")
	return result

# Inputs come from one eligible open conversation. No IDs, history or
# relationship scores are part of the shared immutable catalogue.
static func groups(suggestions: Array,on_link: bool=false,context: Dictionary={}) -> Array:
	if not _base_catalogs.has(on_link): _base_catalogs[on_link]=_base_groups(on_link)
	var result: Array=_base_catalogs[on_link].duplicate(true)
	var seen: Dictionary={}
	var contextual: Array=[]
	var recent: Dictionary=context.get("recent",{})
	for entry in context.get("quick",[]):
		_add(contextual,seen,str(entry.title),str(entry.text))
	for row in suggestions:
		if not row is Dictionary or contextual.size()>=6: continue
		var text:=str(row.get("text",""))
		var topic:=str(row.get("topic",""))
		if recent.has(Situations.normalized_input(text)) or (topic=="PLAY" and not context.get("allow_play",true)): continue
		if Situations.party_intent(text) or Situations.friend_intent(text): continue
		if contextual.any(func(item):return Situations.classify(item.text)==topic and topic!="OTHER"): continue
		_add(contextual,seen,str(TITLES.get(topic,"Продолжить разговор")),text)
	if context.get("can_ask",false):
		_add(result[7].rows,{},"Уточнить","А подробнее?")
		_add(result[7].rows,{},"Вспомнить ответ","Напомни, что ты говорил?")
	if context.get("withdraw",false): _add(result[7].rows,{},"Закрыть вопрос","Не отвечай на предыдущий вопрос.")
	var keywords: Dictionary=context.get("topics",{})
	var all: Array=[]
	for group in result:
		var categories: Array=[]
		for row in _compact(group.rows):
			if row.title=="Пригласить в пати" and not context.get("allow_party",true): continue
			if row.title=="Добавить в друзья" and context.get("known",false): continue
			if row.title in ["Спросить о готовности","Предложить разминку"] and not context.get("allow_play",true): continue
			var topic:=Situations.classify(row.text)
			# Keep familiar topics near the top while rotating exact wording.
			var unused: Array=[]
			var repeats: Array=[]
			for text in row.variants:
				if recent.has(Situations.normalized_input(text)): repeats.append(text)
				else: unused.append(text)
			row.variants=unused+repeats
			row.text=row.variants[0]
			row.rank=(1 if context.get("previous","")==topic else 0)*-12+mini(4,int(keywords.get(topic,0)))
			if unused.is_empty(): row.rank-=18
			# Insertion sort is stable for equally ranked topics.
			var insertion:=categories.size()
			while insertion>0 and categories[insertion-1].rank<row.rank: insertion-=1
			categories.insert(insertion,row)
		group.rows=categories
		all.append_array(categories)
	var aggregate: Dictionary={}
	for row in all:
		for text in row.variants: aggregate[normalize(text)]=true
	for row in contextual: _add(all,aggregate,row.title,row.text)
	if not contextual.is_empty(): result.push_front({"title":"По ситуации","icon":"MESSAGES","rows":_compact(contextual)})
	result.append({"title":"Все темы","icon":"MESSAGES","rows":_compact(all)})
	return result

# Build once per modal. A query only checks normalized strings, without
# recreating the entire catalog or repeatedly normalizing every variant.
static func search_index(data: Array) -> Array:
	var by_title: Dictionary={}
	for group in data:
		for row in group["rows"]:
			var key := normalize(str(row["title"]))
			if not by_title.has(key):
				by_title[key]={"row":row,"titles":[],"variants":[]}
			var entry: Dictionary=by_title[key]
			for synonym in SYNONYMS.get(str(row.title),[]):
				if not synonym in entry["titles"]: entry["titles"].append(normalize(synonym))
			var title := normalize(str(group["title"])+" "+str(row["title"]))
			if not title in entry["titles"]: entry["titles"].append(title)
			# The final aggregate contains every alternative, including contextual.
			if str(group["title"])=="Все темы": entry["row"]=row
	for topic in TITLES:
		var key:=normalize(TITLES[topic])
		if by_title.has(key):
			for alias in Situations.TOPICS[topic].legacy_ru:
				by_title[key].titles.append(normalize(alias))
	for entry in by_title.values():
		for phrase in entry["row"].get("variants",[entry["row"]["text"]]):
			entry["variants"].append(normalize(str(phrase)))
	return by_title.values()

static func search_indexed(index: Array,query: String) -> Array:
	var result: Array=[]
	query=normalize(query)
	for entry in index:
		var matching := -1
		var keys: Array=entry["variants"]
		for i in range(keys.size()):
			if str(keys[i]).contains(query):
				matching=i
				break
		if matching<0 and not entry["titles"].any(func(value): return str(value).contains(query)): continue
		var row: Dictionary=entry["row"].duplicate(true)
		if matching>0:
			var variants: Array=row["variants"]
			var phrase: String=str(variants.pop_at(matching))
			variants.push_front(phrase)
			row["text"]=phrase
		result.append(row)
	return result

# A topic is one visible action, not one card per spelling. Keep every
# authored phrase available as an alternative and searchable by its text.
static func _compact(rows: Array) -> Array:
	var result: Array=[]
	var by_title: Dictionary={}
	for row in rows:
		var title := str(row.get("title",""))
		var key := normalize(title)
		if key.is_empty(): continue
		if not by_title.has(key):
			var item := {"title":title,"text":str(row.get("text","")),"variants":[]}
			by_title[key]=item
			result.append(item)
		var item: Dictionary=by_title[key]
		var variants: Array=item["variants"]
		var keys: Dictionary=item.get("_variant_keys",{})
		var values: Array=row.get("variants",[row.get("text","")])
		for raw in values:
			var phrase := str(raw)
			var normalized := normalize(phrase)
			if normalized.is_empty() or keys.has(normalized): continue
			keys[normalized]=true
			variants.append(phrase)
		item["_variant_keys"]=keys
		if not variants.is_empty(): item["text"]=str(variants[0])
	for item in result: item.erase("_variant_keys")
	return result

static func search_all(data: Array,query: String) -> Array:
	return search_indexed(search_index(data),query)
