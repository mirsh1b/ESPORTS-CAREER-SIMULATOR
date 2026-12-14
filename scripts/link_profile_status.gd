extends RefCounted

# Fictional, bilingual LINK status writing. Four independent eight-way choices
# per context and voice: 16 * 8 * 8^4 = 524288 full combinations per language.
# Short forms intentionally trade variation count for a more natural profile.
const Identity = preload("res://scripts/identity_link.gd")
const Personality = preload("res://scripts/npc_chat_personality.gd")
const Personas = preload("res://scripts/link_profile_personas.gd")
const Ambitions = preload("res://scripts/link_profile_ambitions.gd")
const Daily = preload("res://scripts/mode_daily_stats.gd")
const Foundation = preload("res://scripts/identity_foundation.gd")
const Connections = preload("res://scripts/link_faceit_connections.gd")
const Contexts := {
	"GENERAL": ["Работаю над собой|Собираю свою игру|Ищу стабильность|Двигаюсь своим темпом|Начинаю с основ|Строю карьеру|Слежу за прогрессом|Проверяю свой уровень","Working on myself|Building my game|Finding consistency|Moving at my pace|Starting with basics|Building a career|Tracking progress|Testing my level","Хочу играть увереннее|Цель — меньше ошибок|Хочу лучше читать игру|Буду учиться на матчах|Хочу прибавить в решениях|Цель — стабильная форма|Пора улучшать дисциплину|Хочу расти без скачков","Want more confidence|Goal: fewer mistakes|Want better reads|Learning from matches|Want better decisions|Goal: consistent form|Time for more discipline|Want steady growth"],
	"PRO": ["Работа в составе|В фокусе командная игра|Готовлюсь к матчам|Цель — сильный сезон|Держу курс на сцену|Работаю над ролью|Командный CS в приоритете|Нужна стабильность на сцене","Working with the roster|Focused on team play|Preparing for matches|Goal: a strong season|Focused on the scene|Working on my role|Team CS comes first|Need consistency on stage","Хочу лучше играть в системе|Буду разбирать демки|Цель — сильные серии|Нужно больше сыгранности|Хочу приносить пользу составу|Пора подтянуть размены|Работаю над решениями|Хочу надёжнее играть под давлением","Want to fit the system|Reviewing demos|Goal: strong series|Need better cohesion|Want to help the roster|Time to improve trades|Working on decisions|Want reliable play under pressure"],
	"FREE": ["Пока без клуба|Свободный агент|Новая глава без команды|В поиске следующего шага|Сейчас строю путь сам|Пока играю без клуба|Открыт к следующей главе|Пока вне клубного состава","No club for now|Free agent|New chapter without a team|Looking for the next step|Building my own path|Playing without a club|Open to the next chapter|Outside a club roster for now","Хочу найти свой состав|Нужна подходящая команда|Буду поддерживать форму|Цель — попасть в систему|Хочу заслужить шанс|Пока работаю над собой|Не хочу спешить с выбором|Буду готовиться к возможностям","Want to find my roster|Need the right team|Keeping in shape|Goal: earn a spot|Want to earn a chance|Working on myself|Not rushing the choice|Preparing for opportunities"],
	"DM": ["На этой неделе был DM|Выделил время на DM|Поработал над стрельбой в DM|Записал тренировку в DM|DM в расписании|Есть время в deathmatch|Неделя с тренировками DM|Отметился в deathmatch","Played DM this week|Made time for DM|Worked on shooting in DM|Logged a DM session|DM on the schedule|Some time in deathmatch|A week with DM practice|Got some deathmatch in","Хочу чище первый выстрел|Цель — контроль спрея|Работаю над точностью|Буду подтягивать реакцию|Хочу лучше держать прицел|Цель — меньше суеты|Нужно отработать позиционирование|Хочу стабильнее стрелять","Want cleaner first shots|Goal: spray control|Working on accuracy|Improving reactions|Want better crosshair placement|Goal: less panic|Need positioning practice|Want more consistent shooting"],
	"AIM": ["Были дуэли на AIM HUB|На неделе сыграл 1×1|Проверил себя в дуэлях|Поиграл AIM HUB|Есть новые дуэли в истории|Отметился в 1×1|Дуэльная неделя|Взялся за дуэли","Played AIM HUB duels|Played 1v1 this week|Tested myself in duels|Got some AIM HUB games in|New duels in the log|Played some 1v1|A duel week|Got into duels","Хочу увереннее играть контакты|Цель — точность в дуэлях|Буду работать над движением|Хочу быстрее адаптироваться|Надо улучшать тайминги|Хочу чище открываться|Цель — стабильность в 1×1|Буду искать свои ошибки","Want more confident fights|Goal: duel accuracy|Working on movement|Want to adapt faster|Need better timings|Want cleaner peeks|Goal: consistent 1v1|Looking for my mistakes"],
	"WIN": ["Забрали турнир|Есть новый трофей|Турнир выигран|Кубок наш|Закрыли турнир победой|Новый титул в коллекции|Дошли до победы|Чемпионский результат","Won the tournament|A new trophy|Tournament won|The cup is ours|Finished with a win|New title in the collection|Made it to victory|A championship result","Теперь можно выдохнуть|Пора немного отдохнуть|Хочу запомнить этот момент|Дальше готовиться заново|Спасибо за поддержку|Нужно закрепить уровень|Следующая цель впереди|Хочу снова пережить такое","Time to breathe|Time for a little rest|Want to remember this|Back to preparation next|Thanks for the support|Need to maintain the level|Next goal ahead|Want to feel this again"],
	"LOSS": ["Турнир без титула|Турнир не забрали|Не получилось выиграть турнир|Закончили без кубка|На турнире не дошли до победы|Не наш турнир|В этот раз без трофея|Турнир завершён, результата не хватило","No title this tournament|Didn't win the tournament|Couldn't win the event|Finished without the cup|Didn't reach victory|Not our tournament|No trophy this time|Event over, fell short","Хочу исправить ошибки|Пора разбирать игру|Буду возвращать форму|Извините, что не дожали|Нужно перезагрузиться|Вернусь к тренировкам|Следующий шанс надо использовать|Пора перестроить подготовку","Want to fix mistakes|Time to review games|Working to regain form|Sorry we fell short|Need a reset|Back to practice|Need to take the next chance|Time to rethink preparation"],
	"MVP": ["Получил MVP турнира|Новая медаль MVP|Есть MVP в коллекции|Турнир принёс MVP|Отметили мою игру наградой MVP|Добавилась награда MVP|MVP этого турнира|Ещё одна индивидуальная награда MVP","Received tournament MVP|A new MVP medal|MVP in the collection|Event brought an MVP|My play earned MVP|Added an MVP award|MVP of this event|Another individual MVP award","Спасибо всем за поддержку|Хочу подтвердить уровень|Приятно видеть результат|Цель — повторить форму|Нужно идти дальше|Не хочу останавливаться|Пора готовиться к следующему|Буду держать планку","Thanks for the support|Want to prove the level|Nice to see results|Goal: repeat the form|Need to keep going|Not stopping here|Time to prepare for the next one|Keeping the standard"],
	"TEAM": ["Новый состав|Перехожу в новую команду|Новая глава в клубе|Теперь в другом составе|Начинаю с новой командой|Новый клубный этап|Смена команды|Впереди работа с новым составом","New roster|Joining a new team|New club chapter|With a different roster now|Starting with a new team|New club stage|Changed teams|Work with a new roster ahead","Хочу вписаться в систему|Буду знакомиться с ролями|Цель — сыгранность|Нужно заслужить доверие|Хочу принести пользу|Буду работать с ребятами|Пора строить коммуникацию|Хочу хороший старт","Want to fit the system|Learning the roles|Goal: cohesion|Need to earn trust|Want to contribute|Working with the team|Time to build comms|Want a good start"],
	"TOP": ["Попал в годовой TOP 20|Есть место в рейтинге HLTV TOP 20|Год принёс TOP 20|Мой результат отмечен в TOP 20|Новая отметка HLTV TOP 20|Вошёл в двадцатку года|Годовой рейтинг — TOP 20|Получил место в годовой двадцатке","Made annual TOP 20|A place in HLTV TOP 20|The year brought TOP 20|Recognized in TOP 20|New HLTV TOP 20 milestone|Made the year's top twenty|Annual ranking: TOP 20|Earned a place in the year's top twenty","Хочу подняться выше|Цель — подтвердить результат|Буду работать над стабильностью|Следующий год важен|Хочу сделать ещё шаг|Спасибо тем, кто верил|Пора ставить новые цели|Хочу сохранить уровень","Want to climb higher|Goal: confirm the result|Working on consistency|Next year matters|Want another step|Thanks to those who believed|Time for new goals|Want to maintain the level"],
	"FACEIT": ["На неделе были матчи FACEIT|Поиграл FACEIT|Есть свежие катки FACEIT|FACEIT в истории этой недели|Сыграл каток FACEIT|Отметился на FACEIT|Неделя с матчами FACEIT|Проверил себя на FACEIT","Played FACEIT this week|Got some FACEIT in|Fresh FACEIT games|FACEIT in this week's history|Played a FACEIT game|Logged FACEIT matches|A week with FACEIT games|Tested myself on FACEIT","Хочу стабильный гринд|Цель — улучшить игру|Буду следить за решениями|Хочу меньше отдавать раунды|Работаю над коммуникацией|Цель — сильнее играть клатчи|Хочу прибавить в рейтинге|Буду разбирать ошибки","Want a steady grind|Goal: improve my game|Watching my decisions|Want to give away fewer rounds|Working on comms|Goal: stronger clutches|Want to climb in rating|Reviewing mistakes"],
	"TOP1": ["Первое место HLTV за год|Год закончил на вершине HLTV|HLTV #1 — результат года|Добрался до первого места|Первый в годовом рейтинге|Главная индивидуальная отметка года|Номер один по итогам года|Первое место в годовом TOP 20","Annual HLTV number one|Finished the year on top of HLTV|HLTV #1 for the year|Reached first place|First in the annual ranking|The year's highest individual honor|Number one for the year|First in the annual TOP 20","Хочу удержать уровень|Теперь надо подтвердить результат|Спасибо за поддержку|Новый сезон — новая работа|Не хочу останавливаться|Цель — стабильность на вершине|Хочу сохранить качество игры|Надо заслужить следующий год","Want to maintain this level|Now need to prove it again|Thanks for the support|New season, new work|Not stopping here|Goal: consistency at the top|Want to maintain game quality|Need to earn next year"],
	"WIN_MVP": ["Трофей и MVP в одном турнире|Забрали кубок, получил MVP|Победа с индивидуальной наградой|Чемпионский турнир и MVP|Титул и медаль MVP|Выиграли турнир, мою игру отметили MVP|Кубок наш, MVP мой|Двойной результат — титул и MVP","Trophy and MVP at the same event|Won the cup and got MVP|Victory with an individual award|Championship and MVP|Title and MVP medal|Won the event and earned MVP|Our cup, my MVP|Double milestone: title and MVP","Спасибо команде|Можно выдохнуть|Хочу сохранить такой уровень|Рад за всех ребят|Нужно закрепить результат|Теперь новый этап|Ценю поддержку|Буду помнить этот турнир","Thanks to the team|Time to breathe|Want to maintain this level|Happy for all the guys|Need to build on this result|Next chapter now|Appreciate the support|I'll remember this event"],
	"AIM_CUP": ["Выиграл кубок AIM HUB|Новый кубок в AIM HUB|Забрал титул в дуэльном кубке|Есть победа в кубке 1×1|Кубок AIM в коллекции|Удачный кубок AIM HUB|Дуэльный кубок выигран|Неделя с победой в AIM HUB Cup","Won an AIM HUB cup|New AIM HUB cup|Took a duel cup title|A 1v1 cup win|AIM cup in the collection|Successful AIM HUB cup|Duel cup won|A week with an AIM HUB cup win","Хочу закрепить форму в дуэлях|Пора немного отдохнуть|Буду работать над точностью|Цель — повторить результат|Спасибо за игры|Хочу меньше ошибаться в контактах|Нужно сохранять концентрацию|Следующий кубок впереди","Want to maintain duel form|Time for a short rest|Working on accuracy|Goal: repeat the result|Thanks for the games|Want fewer mistakes in fights|Need to stay focused|Next cup ahead"],
	"FACEIT_UP": ["Неделя FACEIT с перевесом побед|Хорошая серия результатов FACEIT|На FACEIT побед было больше|Удачная неделя рейтинговых матчей|Есть положительная динамика по победам FACEIT|Неплохой баланс матчей FACEIT|Результаты FACEIT порадовали|Победы на FACEIT преобладают","A FACEIT week with more wins|Good run of FACEIT results|More wins on FACEIT|Successful ranked week|Positive FACEIT win balance|Good FACEIT match balance|Happy with FACEIT results|FACEIT wins dominate","Хочу сохранить концентрацию|Рано расслабляться|Буду держать темп|Нужно подтвердить форму|Приятно видеть результат|Цель — стабильность|Хочу играть ещё чище|Продолжаю работать","Want to stay focused|Too early to relax|Keeping the tempo|Need to confirm form|Nice to see results|Goal: consistency|Want cleaner play|Keep working"],
	"FACEIT_DOWN": ["На FACEIT неделя с перевесом поражений|Результаты FACEIT не устраивают|На неделе FACEIT было больше лузов|Тяжёлая неделя рейтинговых игр|Баланс матчей FACEIT пока плохой|На FACEIT не хватило побед|Сложные результаты FACEIT|Неделя FACEIT не задалась","FACEIT week with more losses|Not happy with FACEIT results|More losses on FACEIT this week|Tough ranked week|Poor FACEIT match balance|Not enough FACEIT wins|Difficult FACEIT results|FACEIT week didn't go well","Хочу спокойно разобрать ошибки|Не хочу отыгрываться на эмоциях|Надо вернуть концентрацию|Пора пересмотреть решения|Буду работать над стабильностью|Хочу меньше отдавать раунды|Следующая неделя — новый шанс|Нужно вернуть уверенность","Want a calm review of mistakes|Don't want to chase losses emotionally|Need to regain focus|Time to review decisions|Working on consistency|Want fewer thrown rounds|Next week is a fresh chance|Need to regain confidence"]
}
const Voices := {
	"CALM": ["Без спешки|Спокойно|Шаг за шагом|В своём темпе|Без лишних эмоций|Смотрю на дистанцию|Не тороплю события|С холодной головой","No rush|Staying calm|Step by step|At my pace|No extra emotion|Looking at the long run|Not rushing things|Keeping a cool head"],
	"COMPETITIVE": ["Хочу большего|Не довольствуюсь средним|Моя планка выше|Результат важнее слов|Только вперёд|Надо доказывать игрой|Не собираюсь сдаваться|Мне нужен следующий уровень","Want more|Not settling for average|My standard is higher|Results over words|Only forward|Prove it in game|Not giving up|Need the next level"],
	"WARM": ["Всем добра|Спасибо, что рядом|Всем хороших игр|Увидимся в игре|Берегите себя|Ценю поддержку|Всем удачи|Рад вашим сообщениям","Much love|Thanks for being here|Good games everyone|See you in game|Take care|Appreciate the support|Good luck everyone|Glad to hear from you"],
	"RESERVED": ["Без лишних слов|Пока так|Коротко о главном|Всё по делу|Дальше видно будет|Остальное потом|Без шума|На связи","Few words|That's it for now|Short version|Straight to the point|We'll see|More later|No noise|Around"],
	"ANALYTICAL": ["Сначала факты|Смотрю на детали|Важна дисциплина|Решения важнее эмоций|Работаю системно|Ставлю конкретные цели|Оцениваю дистанцию|Нужен объективный разбор","Facts first|Looking at details|Discipline matters|Decisions over emotion|Working systematically|Setting concrete goals|Evaluating the long run|Need objective review"],
	"IMPULSIVE": ["Ну погнали|Блин, столько работы|Кайф от игры|Не буду сидеть на месте|Эмоций хватает|Пора собраться|Надо же двигаться|Вот такая история","Here we go|Damn, lots of work|Love the game|Not sitting still|Plenty of emotion|Time to focus|Gotta keep moving|That's the story"],
	"LOYAL": ["Уважение к своим|Команда важнее эго|Ценю доверие|Респект тиммейтам|Без поиска виноватых|Вместе сильнее|Держусь своих принципов|Уважение взаимно","Respect my people|Team over ego|Value trust|Respect teammates|No blame games|Stronger together|Sticking to my principles|Mutual respect"],
	"AMBITIOUS": ["Хочу выйти выше|Следующая цель больше|Не вижу потолка|Мечты требуют работы|Это только начало|Целюсь выше|Не стою на месте|Хочу оставить след","Want to rise higher|Next goal is bigger|No ceiling in sight|Dreams take work|Only the beginning|Aiming higher|Not standing still|Want to leave a mark"]
}
const Endings := ["Дальше — больше|Всё впереди|До следующей главы|Работа продолжается|День за днём|Главное — игра|Следующий шаг впереди|Увидимся на сервере","More to come|All ahead|Until the next chapter|Work continues|Day by day|Game comes first|Next step ahead|See you on the server"]
const FULL_VARIANTS := 4096
const FULL_CORPUS := 524288
const HISTORY_LIMIT := 8
# Context-specific authored tone, separate from gameplay personality traits.
const EVENT_VOICE := {
	"WIN": {
	 "CALM": [
	  "Приятно, что всё получилось",
	  "Nice that it worked out"
	 ],
	 "COMPETITIVE": [
	  "Результат есть, теперь держать планку",
	  "Result secured, now maintain the standard"
	 ],
	 "WARM": [
	  "Спасибо ребятам и всем, кто болел",
	  "Thanks to the guys and everyone who cheered"
	 ],
	 "RESERVED": [
	  "Хороший результат. Дальше работа",
	  "Good result. Back to work"
	 ],
	 "ANALYTICAL": [
	  "Хочу понять, что именно сработало",
	  "Want to understand exactly what worked"
	 ],
	 "IMPULSIVE": [
	  "Кайф, наконец можно выдохнуть",
	  "Feels great, finally time to breathe"
	 ],
	 "LOYAL": [
	  "Рад за всю команду",
	  "Happy for the whole team"
	 ],
	 "AMBITIOUS": [
	  "Следующая цель уже впереди",
	  "Next goal already ahead"
	 ]
	},
	"LOSS": {
	 "CALM": [
	  "Неудача не должна менять весь подход",
	  "A setback shouldn't change the whole approach"
	 ],
	 "COMPETITIVE": [
	  "Такой результат меня не устраивает",
	  "That result isn't good enough for me"
	 ],
	 "WARM": [
	  "Спасибо, что поддерживаете даже после неудач",
	  "Thanks for sticking with us after setbacks"
	 ],
	 "RESERVED": [
	  "Не получилось. Готовлюсь дальше",
	  "Didn't work out. Preparing for what's next"
	 ],
	 "ANALYTICAL": [
	  "Нужно понять причины, а не только смотреть на счёт",
	  "Need to understand the causes, not just the score"
	 ],
	 "IMPULSIVE": [
	  "Блин, обидно. Пора собраться",
	  "Damn, that hurts. Time to focus"
	 ],
	 "LOYAL": [
	  "Не хочу искать виноватых среди своих",
	  "Don't want to blame my teammates"
	 ],
	 "AMBITIOUS": [
	  "Буду добиваться большего на следующем турнире",
	  "Want more from the next tournament"
	 ]
	},
	"FACEIT_DOWN": {
	 "CALM": [
	  "Спокойнее, одна неделя не вся карьера",
	  "Stay calm, one week isn't the whole career"
	 ],
	 "COMPETITIVE": [
	  "Такой баланс побед меня не устраивает",
	  "That win balance isn't good enough"
	 ],
	 "WARM": [
	  "Всем хороших игр, даже когда результат не радует",
	  "Good games everyone, even when results disappoint"
	 ],
	 "RESERVED": [
	  "Не задалось. Работаю дальше",
	  "Didn't go well. Back to work"
	 ],
	 "ANALYTICAL": [
	  "Хочу проверить повторяющиеся ошибки",
	  "Want to review recurring mistakes"
	 ],
	 "IMPULSIVE": [
	  "Капец, надо переключиться и собраться",
	  "Damn, need to reset and focus"
	 ],
	 "LOYAL": [
	  "Без обвинений тиммейтов, начну с себя",
	  "No blaming teammates, starting with myself"
	 ],
	 "AMBITIOUS": [
	  "Хочу вернуть уровень, а не просто отыграть очки",
	  "Want to regain my level, not just recover points"
	 ]
	}
}

static func _part(row: Array,column: int,index: int) -> String:
	return str(row[column]).split("|")[index]

static func render(topic: String,voice: String,variant: int,language: String,length: int=4) -> String:
	var row: Array=Contexts.get(topic,Contexts["GENERAL"])
	var tone: Array=Voices.get(voice,Voices["CALM"])
	var lang := 0 if language=="ru" else 1
	var n := posmod(variant,FULL_VARIANTS)
	var first := _part(row,lang,n%8)
	var goal := _part(row,lang+2,(n>>3)%8)
	var sign := _part(tone,lang,(n>>6)%8)
	var end := _part(Endings,lang,(n>>9)%8)
	if length<=1: return first+"."
	if length==2: return first+". "+goal+"."
	if length==3: return first+". "+goal+". "+sign+"."
	return first+". "+goal+". "+sign+". "+end+"."

static func _build(person: Dictionary,topic: String,day: int,detail: String,source: String,attempt: int=0) -> Dictionary:
	var id := str(person.get("id",""))
	var traits := Personality.traits(id)
	var voice := Personas.style(person,str(traits.get("style","CALM")))
	var n := posmod((id+"/bio/"+str(day)+"/"+topic+"/"+source+"/"+str(attempt)).hash(),FULL_VARIANTS)
	var length := 2+posmod((id+"/bio-length/"+str(day)).hash(),3)
	if voice=="RESERVED": length=mini(length,2)
	var ru := render(topic,voice,n,"ru",length)
	var en := render(topic,voice,n,"en",length)
	# Preserve the actual event clause; individual phrases are aspirations or
	# reactions, not imported real-world results. Long forms are kept for
	# occasional updates rather than forcing identical four-sentence bios.
	var personal_topic := "WIN" if topic=="WIN_MVP" else "FACEIT" if topic.begins_with("FACEIT") else "AIM" if topic=="AIM_CUP" else topic
	# Keep #1 reactions grounded in the top-rank context: no "return to #1"
	# ambition after the person already achieved it.
	var personal_ru := "" if topic=="TOP1" else Personas.phrase(person,personal_topic,n>>3,"ru")
	var personal_en := "" if topic=="TOP1" else Personas.phrase(person,personal_topic,n>>3,"en")
	if not personal_ru.is_empty() and not personal_en.is_empty():
		ru=_part(Contexts.get(topic,Contexts["GENERAL"]),0,n%8)+". "+personal_ru+"."
		en=_part(Contexts.get(topic,Contexts["GENERAL"]),1,n%8)+". "+personal_en+"."
		if length>=3 and voice!="RESERVED":
			ru+=" "+_part(Voices.get(voice,Voices["CALM"]),0,(n>>6)%8)+"."
			en+=" "+_part(Voices.get(voice,Voices["CALM"]),1,(n>>6)%8)+"."
	var event_tone := "WIN" if topic=="WIN_MVP" else topic
	if EVENT_VOICE.has(event_tone) and posmod(n,4)==0:
		var pair: Array=EVENT_VOICE[event_tone].get(voice,EVENT_VOICE[event_tone]["CALM"])
		ru=_part(Contexts[topic],0,n%8)+". "+str(pair[0])+"."
		en=_part(Contexts[topic],1,n%8)+". "+str(pair[1])+"."
		if length>=3 and not personal_ru.is_empty() and not personal_en.is_empty():
			ru+=" "+personal_ru+"."
			en+=" "+personal_en+"."
	return {"day":day,"topic":topic,"voice":voice,"ru":ru,"en":en,"detail":detail,"source":source}

static func _valid_status(row: Variant,today: int) -> bool:
	if not row is Dictionary or not row.get("ru") is String or not row.get("en") is String or not Contexts.has(row.get("topic","")): return false
	var day: Variant=row.get("day")
	return (day is int or day is float) and is_finite(float(day)) and floorf(float(day))==float(day) and int(day)>=1 and int(day)<=today and not row["ru"].is_empty() and not row["en"].is_empty()

static func current(person: Dictionary,id: String,today: int) -> Dictionary:
	if Identity.npc_identity(person,id).is_empty(): return {}
	var row: Variant=person.get(Identity.FIELD,{}).get("profile_status",{})
	return row if _valid_status(row,today) else {}

# FACEIT descriptions are account-specific evidence. Legacy records without
# a captured account UID fail closed; changing/revoking the connection cannot
# accidentally expose another account's historical activity.
static func visible_status(row: Dictionary,public_uid: String) -> bool:
	if not str(row.get("topic","")).begins_with("FACEIT") and not bool(row.get("requires_public_faceit",false)): return true
	return not public_uid.is_empty() and row.get("faceit_uid","")==public_uid

static func history(person: Dictionary,id: String,today: int,public_uid: String) -> Array:
	var result: Array=[]
	if Identity.npc_identity(person,id).is_empty(): return result
	var raw: Variant=person.get(Identity.FIELD,{}).get("profile_status_history",[])
	if not raw is Array: return result
	var seen := {}
	var active := current(person,id,today)
	if not active.is_empty(): seen[str(active["day"])+"/"+str(active.get("source",""))]=true
	for row in raw.slice(0,HISTORY_LIMIT):
		if not _valid_status(row,today) or not visible_status(row,public_uid): continue
		var token := str(row["day"])+"/"+str(row.get("source",""))
		if seen.has(token): continue
		seen[token]=true
		result.append(row)
	return result

static func _archive_prior(owner: Dictionary,prior: Dictionary,today: int) -> void:
	if prior.is_empty(): return
	# Do not retain legacy FACEIT statuses whose account provenance is unknown.
	if str(prior.get("topic","")).begins_with("FACEIT") and str(prior.get("faceit_uid","")).is_empty(): return
	var old: Variant=owner.get("profile_status_history",[])
	var rows: Array=[prior.duplicate(true)]
	if old is Array:
		for row in old:
			if rows.size()>=HISTORY_LIMIT: break
			if _valid_status(row,today) and (row.get("day")!=prior.get("day") or row.get("source")!=prior.get("source")): rows.append(row)
	owner["profile_status_history"]=rows

static func _repeats(status: Dictionary,prior: Dictionary,old: Variant,today: int) -> bool:
	if not prior.is_empty() and (status["ru"]==prior.get("ru") or status["en"]==prior.get("en")): return true
	if old is Array:
		for row in old.slice(0,HISTORY_LIMIT):
			if _valid_status(row,today) and (status["ru"]==row["ru"] or status["en"]==row["en"]): return true
	return false

static func _candidate(person: Dictionary,topic: String,day: int,detail: String,source: String,attempt: int,recovery_faceit: bool,goal_ru: String="",goal_en: String="") -> Dictionary:
	var status := _build(person,topic,day,detail,source,attempt)
	if not goal_ru.is_empty() and not goal_en.is_empty():
		var n := posmod((str(person["id"])+"/goal-bio/"+str(day)+"/"+str(attempt)).hash(),FULL_VARIANTS)
		var tone: Array=Voices.get(status["voice"],Voices["CALM"])
		status["ru"]=_part(Contexts[topic],0,n%8)+". "+goal_ru+" "+_part(tone,0,(n>>3)%8)+"."
		status["en"]=_part(Contexts[topic],1,n%8)+". "+goal_en+" "+_part(tone,1,(n>>3)%8)+"."
	if recovery_faceit:
		var n := posmod((str(person["id"])+"/recover/"+str(day)+"/"+str(attempt)).hash(),FULL_VARIANTS)
		var ru := ["После неудачного турнира снова играю FACEIT. Надо вернуть форму.","Турнир не забрали. Гринжу FACEIT, хочу исправить ошибки.","Без трофея, извините. Сейчас катки на FACEIT и работа над собой.","Турнир остался позади. Возвращаюсь к форме через FACEIT."]
		var en := ["Playing FACEIT after a disappointing tournament. Need to regain form.","No tournament win. Grinding FACEIT and fixing mistakes.","No trophy, sorry. FACEIT games and working on myself now.","Tournament behind me. Rebuilding form through FACEIT."]
		var personal_ru := Personas.phrase(person,"FACEIT",n>>2,"ru")
		var personal_en := Personas.phrase(person,"FACEIT",n>>2,"en")
		status["ru"]=ru[n%4]+(" "+personal_ru+"." if not personal_ru.is_empty() else "")
		status["en"]=en[n%4]+(" "+personal_en+"." if not personal_en.is_empty() else "")
		status["requires_public_faceit"]=true
	return status

static func _write(person: Dictionary,topic: String,day: int,detail: String="",source: String="weekly",recovery_faceit: bool=false,faceit_uid: String="",goal_ru: String="",goal_en: String="") -> void:
	if day<1 or person.is_read_only() or bool(person.get("retired",false)) or person.has("retired_day"): return
	if topic.begins_with("FACEIT") and faceit_uid.is_empty(): return
	if not Identity.initialize_npc(person): return
	var owner: Dictionary=person[Identity.FIELD]
	if owner.is_read_only(): return
	var raw: Variant=owner.get("profile_status",{})
	if raw is Dictionary and int(raw.get("day",0))>day: return
	var prior := current(person,str(person["id"]),day)
	if not prior.is_empty() and int(prior["day"])==day and prior.get("source")==source: return
	var old: Variant=owner.get("profile_status_history",[])
	if old is Array:
		for row in old.slice(0,HISTORY_LIMIT):
			if _valid_status(row,day) and int(row["day"])==day and row.get("source")==source: return
	var status := _candidate(person,topic,day,detail,source,0,recovery_faceit,goal_ru,goal_en)
	for attempt in range(1,13):
		if not _repeats(status,prior,old,day): break
		status=_candidate(person,topic,day,detail,source,attempt,recovery_faceit,goal_ru,goal_en)
	# Important events remain recordable even if a small phrase bank is
	# exhausted; routine weekly updates can wait for a fresh variant.
	if source=="weekly" and not prior.is_empty() and _repeats(status,prior,old,day): return
	if topic.begins_with("FACEIT"): status["faceit_uid"]=faceit_uid
	_archive_prior(owner,prior,day)
	owner["profile_status"]=status

# Weekly call is staggered, cheap, and has no simulation RNG. No private
# FACEIT aliases, fatigue, finances, relationships or private chat are read.
static func faceit_snapshot(c: Dictionary,ownership_only: bool=false) -> Dictionary:
	var service: Variant=c.get("darknet_service",{})
	if not service is Dictionary or not service.get("active",{}) is Dictionary or not service.get("npc_active",{}) is Dictionary: return {}
	for worker in service.get("npc_active",{}).values():
		if not worker is Dictionary: return {}
	return Foundation.ownership_snapshot(c) if ownership_only else Foundation.snapshot(c)

static func _public_faceit(person: Dictionary,snapshot: Dictionary) -> bool:
	if snapshot.is_empty() or not snapshot.get("issues",[]).is_empty() or not Connections.npc_connected(person): return false
	var id := str(person.get("id",""))
	var uid := Connections.primary_uid(person)
	var entry: Dictionary=snapshot.get("accounts",{}).get(uid,{})
	return not snapshot.get("conflicts",{}).has(uid) and entry.get("owner_id")==id and entry.get("holder_id")==id and entry.get("slot")==id and not bool(entry.get("loan",false))

static func weekly(c: Dictionary,person: Dictionary,day: int,snapshot: Dictionary) -> void:
	var id := str(person.get("id",""))
	var uid := Identity.uid_for(id)
	if uid.is_empty() or id=="you" or posmod(day,7)!=posmod(uid.hash(),7): return
	var ambition_evidence := Ambitions.faceit_evidence(c,person,id,snapshot)
	Ambitions.review(c,person,day,ambition_evidence)
	var old := current(person,id,day)
	if not old.is_empty() and day-int(old["day"])<7: return
	var club := str(person.get("career_life",{}).get("club",""))
	var topic := "PRO" if not club.is_empty() else "GENERAL"
	var choices: Array=[topic]
	if club.is_empty(): choices.append("FREE")
	var dm := Daily.report(c.get("cybershoke",{}),id,day,7)
	var minutes := 0
	for entry in dm["days"].values():
		if not entry is Dictionary: continue
		for row in entry.get("weapons",{}).values():
			if row is Array and row.size()>=4: minutes+=maxi(0,int(row[0]))
	if minutes>0: choices.append("DM")
	var aim := Daily.report(c.get("aim_hub",{}),id,day,7)
	var duels := 0
	var cups := 0
	for entry in aim["days"].values():
		if not entry is Dictionary: continue
		duels+=maxi(0,int(entry.get("played",0)))
		cups+=maxi(0,int(entry.get("titles",0)))
	if duels>0: choices.append("AIM")
	if cups>0: choices.append("AIM_CUP")
	var recovery_faceit := false
	var faceit_uid := ""
	var played := 0
	var won := 0
	if _public_faceit(person,snapshot):
		faceit_uid=Connections.primary_uid(person)
		var history: Variant=person.get("faceit_account_payload",{}).get("history",person.get("history",[]))
		if history is Array:
			for row in history:
				if not row is Dictionary or not row.get("won") is bool or row.has("prehistory_id") or bool(row.get("generated_history",false)): continue
				var stamp := int(row.get("day",0))
				if stamp>=maxi(1,day-6) and stamp<=day:
					played+=1
					won+=int(row["won"])
					if not old.is_empty() and old.get("topic")=="LOSS" and str(old.get("source","")).begins_with("tournament:") and stamp>int(old["day"]) and day-int(old["day"])<=14:
						recovery_faceit=true
	if played>=3 and won*4>=played*3: choices.append("FACEIT_UP")
	elif played>=3 and (played-won)*4>=played*3: choices.append("FACEIT_DOWN")
	elif played>0: choices.append("FACEIT")
	topic=str(choices[posmod((uid+"/weekly/"+str(day)).hash(),choices.size())])
	if recovery_faceit:
		_write(person,"FACEIT",day,"","weekly",true,faceit_uid)
	else:
		var mention_goal := (topic in ["GENERAL","PRO","FREE"] or topic.begins_with("FACEIT")) and posmod((uid+"/goal-bio/"+str(day)).hash(),3)==0
		# Account-dependent ambitions can appear only in an account-bound
		# FACEIT status, never in the generic public biography.
		var goal_evidence := ambition_evidence if topic.begins_with("FACEIT") else {}
		_write(person,topic,day,"","weekly",false,faceit_uid,Ambitions.bio_clause(c,person,day,"ru",goal_evidence) if mention_goal else "",Ambitions.bio_clause(c,person,day,"en",goal_evidence) if mention_goal else "")

static func tournament(c: Dictionary,event: Dictionary,day: int,event_key: String,mvp_id: String) -> void:
	if bool(c.get("_world_generation_active",false)): return
	var players: Dictionary=event.get("award_players",{})
	var champion := str(event.get("champion",""))
	if champion.is_empty(): return
	for person in c.get("faceit_players",[]):
		if not person is Dictionary: continue
		var id := str(person.get("id",""))
		var entry: Variant=players.get(id)
		if not entry is Dictionary or int(entry.get("maps",0))<=0: continue
		var won := int(entry.get("clubs",{}).get(champion,0))>0
		var topic := "WIN_MVP" if won and id==mvp_id else "WIN" if won else "MVP" if id==mvp_id else "LOSS"
		_write(person,topic,day,str(event.get("name","")),"tournament:"+event_key)

static func team(person: Dictionary,day: int,tag: String) -> void:
	if tag.is_empty():
		_write(person,"FREE",day,"","team:FREE")
		return
	_write(person,"TEAM",day,tag,"team:"+tag)

static func top20(c: Dictionary,day: int,year: int,top: Array) -> void:
	if bool(c.get("_world_generation_active",false)): return
	var ids := {}
	for row in top:
		if row is Dictionary and int(row.get("rank",0))>=1 and int(row.get("rank",0))<=20: ids[str(row.get("id",""))]=int(row.get("rank",0))
	for person in c.get("faceit_players",[]):
		if person is Dictionary and ids.has(str(person.get("id",""))):
			var rank := int(ids[str(person["id"])])
			_write(person,"TOP1" if rank==1 else "TOP",day,str(year)+" · #"+str(rank),"annual:"+str(year))
