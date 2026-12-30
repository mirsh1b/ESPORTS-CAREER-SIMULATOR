extends RefCounted

const R = preload("res://scripts/my_career/results.gd")
const Age = preload("res://scripts/player_age_ui.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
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
		["Про-уровень","Опыт игры на профессиональной сцене. Смягчает штраф за непривычный уровень соперников."],
		["Пик OVR","Наивысший базовый OVR за карьеру."],
		["Тренировки","Число записанных тренировочных сессий за карьеру."]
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
		["Прогноз пика","Возраст, в котором ожидается пик развития. Реальный уровень зависит от практики."],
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
		["Карты","Число твоих официальных карт в доступном архиве HLTV."],
		["Рейтинг","Средний рейтинг на официальных картах."],
		["K/D","Отношение убийств к смертям на официальных картах."]
	],
	[
		["Дуэли","Число сыгранных дуэлей."],
		["Победы","Выигранные дуэли."],
		["Поражения","Проигранные дуэли."]
	],
	[
		["Убийства","Убийства в режиме боя насмерть."],
		["Смерти","Смерти в режиме боя насмерть."],
		["K/D","Отношение убийств к смертям в режиме боя насмерть."]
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
	var growth:=group(3,[R.fmt(base,1),dev.get("potential"),dev.get("consistency"),R.fmt(Attributes.ProGame.level(dev),1),
		R.fmt(dev.get("peak_ovr"),1),dev.get("training_sessions")])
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
		"condition":condition,"growth":growth,"maps":group(4,map_values),"personal":personal,"training":training}

static func network(c:Dictionary) -> Array:
	var accounts:Dictionary=c.get("faceit_accounts",{})
	if accounts.has("own") and not accounts.own.has(accounts.get("active","main")):
		return group(8,[null,null,null,null,R.fmt(preload("res://scripts/player_respect.gd").score(c))+" / 100"])
	return group(8,[preload("res://scripts/faceit_level_badge.gd").level(int(c.get("elo",650))),
		c.get("matches"),Followers.count(c,Followers.key(c,"you")),c.get("faceit_social",{}).get("friends",[]).size(),
		R.fmt(preload("res://scripts/player_respect.gd").score(c))+" / 100"])

static func modes(c:Dictionary,official:Array) -> Array:
	var s:=R.select(c,official,true,0,Vector2i.ZERO)
	var aim:Dictionary=c.get("aim_hub",{})
	var dm:=preload("res://scripts/profile_mode_stats.gd").deathmatch(c,"you")
	var totals:Dictionary=dm.summary
	return [group(9,[official.size(),s.values[0],s.values[1]]),
		group(10,[aim.get("played",0),aim.get("wins",0),aim.get("losses",0)]),
		group(11,[totals.get("k",0),totals.get("d",0),R.ratio(totals.get("k"),totals.get("d"))])]
