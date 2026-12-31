extends RefCounted

const R = preload("res://scripts/my_career/results.gd")
const Age = preload("res://scripts/player_age_ui.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const ProGame = preload("res://scripts/pro_game_skill.gd")
const Form = preload("res://scripts/player_form.gd")
const Names = preload("res://scripts/game_data.gd")
const Followers = preload("res://scripts/faceit_followers.gd")
const ROLES := ["RIFLER","ENTRY","AWP","SUPPORT","IGL"]
const LEGEND := [
	[
		["Стрельба","Помогает точнее попадать в дуэлях. Важна для райфлера и энтри."],
		["Реакция","Помогает быстрее отвечать на появление соперника. Особенно важна для энтри и снайпера."],
		["Контроль спрея","Помогает удержать очередь на цели. Один из трёх основных навыков райфлера."],
		["Передвижение","Помогает выходить на соперника и перемещаться во время дуэли. Важно для энтри."],
		["Положение прицела","Помогает заранее держать прицел там, где появится соперник. Важно для райфлера и снайпера."],
		["Чувство игры","Помогает предугадывать действия соперника и принимать решения по ходу раунда."],
		["Позиционирование","Помогает выбрать выгодную точку для дуэли или размена."],
		["Гранаты","Помогают использовать дымовые, световые и другие гранаты в интересах команды."],
		["Коммуникация","Помогает обмениваться информацией и координировать действия команды."],
		["Клатчи","Помогают разыгрывать концовки раундов, когда ты остаёшься один."]
	],
	[
		["Райфлер","Игра с винтовкой. Ключевые навыки — стрельба, контроль спрея и положение прицела."],
		["Энтри","Первым выходит на точку. Важны реакция, передвижение и стрельба."],
		["Снайпер","Игра с AWP. Важны реакция, позиционирование и положение прицела."],
		["Поддержка","Помогает гранатами и разменами. Важны гранаты, коммуникация и позиционирование."],
		["Капитан","Координирует команду. Важны чувство игры, коммуникация и позиционирование."]
	],
	[
		["Энергия","Запас сил на действия в карьере. Расходуется в течение дня и восстанавливается во время отдыха."],
		["Форма","Временно влияет на силу в матче. Базовые навыки остаются прежними."],
		["Уверенность","При высокой уверенности твоя игровая сила немного растёт, при низкой снижается."],
		["Усталость","Чем выше усталость, тем сложнее играть в полную силу. Отдых и сон снижают её."],
		["Мотивация","Влияет на эффективность тренировок и силу в матче. Чем выше настрой, тем больше отдача от практики."],
		["Переутомление","Накапливается при нагрузке и ограничивает восстановление от усталости. Снижается во время сна и отдыха."],
		["Недосып","Долг сна снижает игровую силу. Чем он больше, тем сильнее штраф."],
		["Травмы","Активная травма может снизить силу игрока и ограничить участие в матчах."]
	],
	[
		["OVR","Среднее десяти базовых навыков. Форма, энергия и ELO в него не входят."],
		["Потенциал","Верхняя граница развития общего навыка. Рост зависит от возраста и практики."],
		["Стабильность","Чем выше показатель, тем меньше разброс уровня игры от матча к матчу."],
		["Уровень про-игры","Чем выше уровень, тем меньше штраф на профессиональной сцене. Праки, просмотры и кубки дают опыт до %.0f. Дальше нужны официальные карты." % ProGame.PRACTICE_CAP],
		["Пик OVR","Наивысший базовый OVR за карьеру."],
		["Тренировки","Число записанных тренировочных сессий за карьеру."],
		["Потолок OVR","Максимальный OVR в текущем возрасте с учётом потенциала. С возрастом потолок меняется."],
		["XP в день","Средний темп набора тренировочного опыта с начала тренировок. В расчёте учитывается минимум 90 дней."]
	],
	[
		["Mirage","Знание карты помогает играть на ней. Доля побед в матчах считается отдельно."],
		["Inferno","Знание карты помогает играть на ней. Доля побед в матчах считается отдельно."],
		["Ancient","Знание карты помогает играть на ней. Доля побед в матчах считается отдельно."],
		["Nuke","Знание карты помогает играть на ней. Доля побед в матчах считается отдельно."],
		["Anubis","Знание карты помогает играть на ней. Доля побед в матчах считается отдельно."]
	],
	[
		["Рейтинг","Средняя оценка личного вклада в игру за выбранный период."],
		["K/D","Отношение убийств к смертям за выбранный период."],
		["ADR","Средний урон за раунд. Весь нанесённый урон делится на число сыгранных раундов."],
		["HS","Доля убийств выстрелом в голову от всех твоих убийств."],
		["Победы","Доля выигранных встреч за выбранный период."]
	],
	[
		["Возраст","От возраста зависят темп развития и доступный потолок навыков."],
		["Основная роль","Предпочитаемая позиция. Ключевые навыки каждой роли указаны в разделе «Карты и роли»."],
		["Команда","Клуб, за который ты сейчас выступаешь."],
		["Контракт","Срок действующего соглашения с клубом."],
		["Баланс","Доступные деньги на покупки и расходы в карьере."]
	],
	[
		["Возраст пика, лет","Прогноз пика развития. Реальный уровень к этому возрасту зависит от практики."],
		["Нагрузка за день","Учитывает матчи и тренировки за игровой день. При большой нагрузке новые занятия дают меньше опыта."],
		["Последний прирост","Изменение общего навыка за последнее записанное занятие."],
		["Влияние формы","Суммарная поправка за форму, уверенность, усталость, переутомление, недосып и здоровье."],
		["Готовность","Базовый OVR с учётом текущего состояния. Показывает, в какой форме ты подходишь к матчу."]
	],
	[
		["Уровень FACEIT","Зависит от ELO активного аккаунта."],
		["Матчи FACEIT","Все матчи активного аккаунта за карьеру."],
		["Подписчики","Игроки, которые следят за аккаунтом. Подписчики добавляют уважение."],
		["Друзья","Игроки в списке друзей FACEIT."],
		["Уважение","Репутация игрока. Зависит от FACEIT, выступлений на сцене, трофеев, наград, подписчиков и скинов."]
	],
	[
		["Сессии","Завершённые тренировки на серверах CYBERSHOKE."],
		["Убийства","Всего убийств в выбранных тренировках."],
		["Смерти","Сколько раз тебя убили за выбранный период."],
		["K/D","Отношение всех убийств к смертям. При нуле смертей показывается прочерк."],
		["HS","Доля убийств выстрелом в голову."],
		["В голову","Количество убийств выстрелом в голову."]
	],
	[
		["ELO","Текущий рейтинг AIM HUB. Учитываются только рейтинговые дуэли."],
		["Дуэли","Все записанные дуэли, включая нерейтинговые."],
		["Победы","Дуэли, в которых ты выиграл больше раундов, чем соперник."],
		["Поражения","Число проигранных дуэлей."],
		["Винрейт","Доля выигранных дуэлей за выбранный период."],
		["Раунды, %","Доля выигранных раундов среди всех сыгранных за период."]
	]

]

static func group(index:int,values:Array) -> Array:
	var entries: Array=[]
	for i in values.size():
		var pair:Array=LEGEND[index][i]
		var value:Variant=values[i]
		var text:=str(value) if value is String else R.fmt(value)
		entries.append([pair[0],text,pair[1]])
	return entries

static func _penalties(level:float) -> Array:
	var items: Array=[]
	for tier in ["T3","T2","T1"]:
		var loss:=roundi((1.0-ProGame.multiplier(level,tier))*100.0)
		var value:="−%d%%"%loss if loss>0 else "0%"
		items.append(["Штраф "+tier,value,"Снижение игровой силы на официальных картах "+tier+" из-за нехватки опыта. Чем выше уровень про-игры, тем меньше штраф."])
	return items

static func read(c: Dictionary) -> Dictionary:
	var day:=int(c.get("day",1))
	var dev: Dictionary=c.get("development",{})
	var attrs: Dictionary=dev.get("attributes",{})
	var physical: Dictionary=c.get("condition",{})
	var pro: Dictionary=c.get("pro_career",{})
	var contract: Dictionary=pro.get("contract",{})
	var tag:=str(contract.get("tag",""))
	var team:=Names.club_display_name(tag) if not tag.is_empty() else "Без команды"
	var age:=Age.caption(c,day,"ru")
	if age.is_empty(): age=R.EMPTY
	var skill_values: Array=[]
	for key in Attributes.MECHANICS+Attributes.MENTAL: skill_values.append(attrs.get(key))
	var base:Variant=Attributes.overall(dev) if not skill_values.has(null) else c.get("skill")
	var role_values: Array=[]
	for key in ROLES: role_values.append(c.get("role_skills",{}).get(key))
	var role:=ROLES.find(c.get("preferred_role",""))
	var role_name:=str(LEGEND[1][role][0]) if role>=0 else R.EMPTY
	var map_values: Array=[]
	for key in Attributes.MAPS: map_values.append(dev.get("maps",{}).get(key))
	var injury:=preload("res://scripts/player_injuries.gd").describe({"condition":physical.duplicate(true)},day,true)
	var condition:=group(2,[c.get("calendar",{}).get("energy"),physical.get("form"),physical.get("confidence"),
		physical.get("fatigue"),Form.ControllerRules.motivation(c),Form.strain(physical),
		R.fmt(physical.get("sleep_debt",0),1)+" ч",injury if not injury.is_empty() else "Нет"])
	var level:=ProGame.level(dev)
	var ceiling:=R.EMPTY
	var pace:=R.EMPTY
	if dev.has_all(["potential","age_exact","peak_age"]): ceiling=R.fmt(Attributes.age_ceiling(dev),1)
	if dev.has_all(["age_day","training_start_day","training_units"]): pace=R.fmt(Attributes.training_pace(dev),2)
	var potential:=R.fmt(Attributes.peak_capacity(dev)) if dev.has("potential") else R.EMPTY
	var growth:=group(3,[R.fmt(base,1),potential,dev.get("consistency"),R.fmt(level,1),
		R.fmt(dev.get("peak_ovr"),1),dev.get("training_sessions"),ceiling,pace])
	var personal:=group(6,[age,role_name,team,"До "+R.Calendar.date_text(contract.end) if contract.has("end") else "Нет","$%d"%int(pro.get("balance",0))])
	var ledger:Dictionary=dev.get("practice_v2",{})
	var used:=float(ledger.get("used",0)) if int(ledger.get("day",0))==day else 0.0
	var effect:=R.EMPTY
	var ready:=R.EMPTY
	if physical.has_all(["form","confidence","fatigue"]) and base!=null:
		effect=("%+.1f"%Form.modifier(physical)).replace(".",",")
		ready=R.fmt(Form.effective_ovr(base,physical),1)
	var training:=group(7,[dev.get("peak_age"),R.fmt(used,2)+" / "+R.fmt(Attributes.DAILY_PRACTICE_LIMIT),
		R.fmt(ledger.get("last",{}).get("gain"),3),effect,ready])
	var accounts:Dictionary=c.get("faceit_accounts",{})
	var active:Dictionary=accounts.get("own",{}).get(accounts.get("active","main"),{})
	var has_account:bool=not accounts.has("own") or accounts.own.has(accounts.get("active","main"))
	return {"name":str(c.get("player_name","Игрок")),"account":str(active.get("name",c.get("player_name",""))) if has_account else "Нет аккаунта","has_account":has_account,
		"bio":"   ·   ".join([age,role_name,team]),"skills":group(0,skill_values),"roles":group(1,role_values),
		"condition":condition,"growth":growth,"maps":group(4,map_values),"personal":personal,"training":training,
		"pro_level":level,"penalties":_penalties(level)}

static func network(c:Dictionary) -> Array:
	var accounts:Dictionary=c.get("faceit_accounts",{})
	if accounts.has("own") and not accounts.own.has(accounts.get("active","main")):
		return group(8,[null,null,null,null,R.fmt(preload("res://scripts/player_respect.gd").score(c))+" / 100"])
	return group(8,[preload("res://scripts/faceit_level_badge.gd").level(int(c.get("elo",650))),
		c.get("matches"),Followers.count(c,Followers.key(c,"you")),c.get("faceit_social",{}).get("friends",[]).size(),
		R.fmt(preload("res://scripts/player_respect.gd").score(c))+" / 100"])

static func headline(data:Dictionary,account:Dictionary,mode:int,summary:Dictionary) -> Array:
	if mode==R.AIM: return group(10,summary.values)
	if mode==R.DM:
		var result:=group(9,summary.values)
		if summary.daily: result[0]=["Записи",str(summary.count),"Сессии и дневные итоги. Данные за один день учитываются только один раз."]
		return result
	var items:=group(5,summary.values)
	if mode==R.FACEIT:
		var elo:=str(int(account.elo)) if data.has_account and account.has("elo") else R.EMPTY
		if elo.length()>3: elo=elo.left(-3)+" "+elo.right(3)
		items.push_front(["ELO",elo,"Текущий рейтинг аккаунта "+data.account+". График показывает изменение в выбранный период." if data.has_account else "У тебя пока нет аккаунта FACEIT."])
	elif mode==R.HLTV:
		items.push_front(["Карты",str(summary.count),"Официальные карты HLTV за выбранный период."])
	else:
		items.push_front(["Праки",str(summary.count),"Только командные тренировки с твоим участием, включая прежние команды. На ELO они не влияют."])
	return items
