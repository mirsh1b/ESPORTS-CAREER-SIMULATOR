extends RefCounted

const ROLE_FOCUS := {
	"AWP": [
	 [
	  "точнее выбирать углы с AWP",
	  "choose AWP angles more accurately"
	 ],
	 [
	  "лучше читать пик соперника",
	  "read enemy peeks better"
	 ],
	 [
	  "сохранять хладнокровие с AWP",
	  "stay composed with the AWP"
	 ],
	 [
	  "увереннее менять снайперскую позицию",
	  "switch AWP positions confidently"
	 ],
	 [
	  "работать над первым выстрелом",
	  "work on the first shot"
	 ],
	 [
	  "меньше отдавать винтовку после контакта",
	  "lose the rifle less often after contact"
	 ],
	 [
	  "стабильнее играть с ограниченной экономикой",
	  "play more consistently on limited economy"
	 ],
	 [
	  "лучше чувствовать снайперские тайминги",
	  "read AWP timings better"
	 ]
	],
	"IGL": [
	 [
	  "упрощать сложные коллы",
	  "simplify complex calls"
	 ],
	 [
	  "выстраивать структуру раундов",
	  "build round structure"
	 ],
	 [
	  "лучше читать экономику соперника",
	  "read opponent economy better"
	 ],
	 [
	  "поддерживать дисциплину состава",
	  "maintain roster discipline"
	 ],
	 [
	  "слышать обратную связь тиммейтов",
	  "listen to teammate feedback"
	 ],
	 [
	  "находить решения в середине раунда",
	  "find mid-round solutions"
	 ],
	 [
	  "развивать адаптацию к сопернику",
	  "improve adaptation to opponents"
	 ],
	 [
	  "делать подготовку полезнее",
	  "make preparation more useful"
	 ]
	],
	"ENTRY": [
	 [
	  "выбирать более чистые первые контакты",
	  "choose cleaner opening fights"
	 ],
	 [
	  "синхронизировать выходы с разменами",
	  "synchronize entries with trades"
	 ],
	 [
	  "сохранять темп без лишнего риска",
	  "maintain tempo without unnecessary risk"
	 ],
	 [
	  "лучше читать защитные позиции",
	  "read defensive positions better"
	 ],
	 [
	  "создавать пространство для напарников",
	  "create space for teammates"
	 ],
	 [
	  "точнее выбирать момент выхода",
	  "time entries more accurately"
	 ],
	 [
	  "работать над движением в контактах",
	  "work on movement during fights"
	 ],
	 [
	  "сильнее открывать сложные раунды",
	  "open difficult rounds more effectively"
	 ]
	],
	"SUPPORT": [
	 [
	  "делать размены надёжнее",
	  "make trades more reliable"
	 ],
	 [
	  "давать более полезную информацию",
	  "give more useful information"
	 ],
	 [
	  "работать над таймингами гранат",
	  "work on utility timings"
	 ],
	 [
	  "лучше прикрывать напарников",
	  "cover teammates better"
	 ],
	 [
	  "сохранять полезность в меньшинстве",
	  "stay useful when outnumbered"
	 ],
	 [
	  "упрощать командные выходы",
	  "simplify team executes"
	 ],
	 [
	  "согласовывать флешки с первыми контактами",
	  "coordinate flashes with opening fights"
	 ],
	 [
	  "играть на пользу команды в сложных раундах",
	  "help the team in difficult rounds"
	 ]
	],
	"RIFLER": [
	 [
	  "точнее выбирать дистанцию контакта",
	  "choose fight distances more accurately"
	 ],
	 [
	  "стабильнее реализовывать размены",
	  "trade more consistently"
	 ],
	 [
	  "контролировать спрей под давлением",
	  "control spray under pressure"
	 ],
	 [
	  "работать над прицелом и движением",
	  "work on crosshair placement and movement"
	 ],
	 [
	  "лучше чувствовать поздние тайминги",
	  "read late timings better"
	 ],
	 [
	  "надёжнее держать свои позиции",
	  "hold positions more reliably"
	 ],
	 [
	  "расширять пул карт",
	  "expand the map pool"
	 ],
	 [
	  "меньше рисковать в выигрышных ситуациях",
	  "take fewer risks in winning positions"
	 ]
	]
}
const CATEGORY_GOALS := {
	"PRO": [
	 [
	  "Хочу бороться за место на большой сцене",
	  "Want a place on the big stage"
	 ],
	 [
	  "Цель — приносить пользу на длинных сериях",
	  "Goal: contribute in long series"
	 ],
	 [
	  "Хочу стабильную форму на турнирах",
	  "Want consistent tournament form"
	 ],
	 [
	  "Буду стремиться к сильным командным результатам",
	  "Aiming for strong team results"
	 ],
	 [
	  "Хочу выигрывать важные матчи, а не только раунды",
	  "Want to win important matches, not just rounds"
	 ],
	 [
	  "Нужен качественный прогресс на дистанции",
	  "Need meaningful long-term progress"
	 ],
	 [
	  "Хочу заслужить доверие сильного состава",
	  "Want to earn the trust of a strong roster"
	 ],
	 [
	  "Цель — играть лучше под давлением",
	  "Goal: play better under pressure"
	 ]
	],
	"COMPETITIVE": [
	 [
	  "Хочу перейти от рейтинговых игр к серьёзным соревнованиям",
	  "Want to move from ranked games to serious competition"
	 ],
	 [
	  "Буду доказывать уровень в сильных лобби",
	  "Want to prove my level in tough lobbies"
	 ],
	 [
	  "Цель — заслужить шанс в составе",
	  "Goal: earn a roster opportunity"
	 ],
	 [
	  "Хочу стабильно играть против разных соперников",
	  "Want consistent play against varied opponents"
	 ],
	 [
	  "Нужна длинная дистанция хороших матчей",
	  "Need a long run of good games"
	 ],
	 [
	  "Хочу расти через практику, а не слова",
	  "Want to grow through practice, not words"
	 ],
	 [
	  "Цель — перейти на следующий уровень",
	  "Goal: reach the next level"
	 ],
	 [
	  "Буду искать свой стиль в соревнованиях",
	  "Looking for my competitive style"
	 ]
	],
	"VETERAN": [
	 [
	  "Хочу использовать опыт вместо лишней спешки",
	  "Want to use experience instead of rushing"
	 ],
	 [
	  "Хочу адаптировать привычки к современному CS",
	  "Want to adapt old habits to modern CS"
	 ],
	 [
	  "Цель — быть полезным в новой главе карьеры",
	  "Goal: contribute in a new career chapter"
	 ],
	 [
	  "Хочу выигрывать умными решениями",
	  "Want to win through smart decisions"
	 ],
	 [
	  "Пусть опыт работает на команду",
	  "Want my experience to benefit the team"
	 ],
	 [
	  "Хочу проверить себя против нового поколения",
	  "Want to test myself against the new generation"
	 ],
	 [
	  "Цель — надёжность вместо погони за цифрами",
	  "Goal: reliability rather than chasing numbers"
	 ],
	 [
	  "Хочу сохранить удовольствие от соревновательной игры",
	  "Want to keep enjoying competition"
	 ]
	],
	"STREAMER": [
	 [
	  "Хочу интересные игры, в которых есть чему учиться",
	  "Want interesting games with something to learn"
	 ],
	 [
	  "Цель — хороший стак и сильные командные раунды",
	  "Goal: a good stack and strong team rounds"
	 ],
	 [
	  "Хочу совмещать удовольствие от игры с прогрессом",
	  "Want to balance enjoyment and progress"
	 ],
	 [
	  "Хочу чаще радовать зрителей качественной игрой",
	  "Want to entertain viewers with quality play"
	 ],
	 [
	  "Не хочу терять дружескую атмосферу в сложных матчах",
	  "Don't want to lose a friendly atmosphere in tough matches"
	 ],
	 [
	  "Хочу проверять себя в разных форматах игры",
	  "Want to test myself in different formats"
	 ],
	 [
	  "Цель — меньше суеты и больше полезной игры",
	  "Goal: less chaos, more useful play"
	 ],
	 [
	  "Хочу найти напарников, с которыми приятно расти",
	  "Want teammates who make progress enjoyable"
	 ]
	]
}
const REACTIONS := {
	"WIN": [
	 [
	  "Хочу закрепить этот результат",
	  "Want to build on this result"
	 ],
	 [
	  "Следующая цель уже впереди",
	  "Next goal is ahead"
	 ],
	 [
	  "Спасибо за поддержку, пора выдохнуть",
	  "Thanks for the support, time to breathe"
	 ],
	 [
	  "Победа не отменяет дальнейшую работу",
	  "Winning doesn't end the work"
	 ],
	 [
	  "Приятно, когда усилия дают результат",
	  "Nice when effort pays off"
	 ],
	 [
	  "Пора сохранить этот уровень",
	  "Time to maintain this level"
	 ],
	 [
	  "Рад за всех, кто помог",
	  "Happy for everyone who helped"
	 ],
	 [
	  "Хочу ещё раз почувствовать этот момент",
	  "Want to experience this again"
	 ]
	],
	"LOSS": [
	 [
	  "Нужно спокойно разобрать ошибки",
	  "Need a calm review of mistakes"
	 ],
	 [
	  "Не хочу останавливаться на этом результате",
	  "Don't want to stop at this result"
	 ],
	 [
	  "Хочу вернуться сильнее",
	  "Want to return stronger"
	 ],
	 [
	  "Извините, что не дожали",
	  "Sorry we fell short"
	 ],
	 [
	  "Буду искать решение, а не оправдания",
	  "Looking for solutions, not excuses"
	 ],
	 [
	  "Пора поменять подход к подготовке",
	  "Time to rethink preparation"
	 ],
	 [
	  "Следующий шанс надо использовать лучше",
	  "Need to use the next chance better"
	 ],
	 [
	  "Нужно вернуть уверенность",
	  "Need to regain confidence"
	 ]
	],
	"MVP": [
	 [
	  "Хочу, чтобы личный результат помогал составу",
	  "Want individual results to help the roster"
	 ],
	 [
	  "Надо подтвердить этот уровень на дистанции",
	  "Need to prove this level over time"
	 ],
	 [
	  "Ценю поддержку, продолжу работать",
	  "Appreciate the support, will keep working"
	 ],
	 [
	  "Хочу повторить качество игры",
	  "Want to repeat this quality of play"
	 ]
	],
	"TOP": [
	 [
	  "Хочу поднять планку ещё выше",
	  "Want to raise the bar further"
	 ],
	 [
	  "Цель — подтверждать уровень каждый сезон",
	  "Goal: confirm my level every season"
	 ],
	 [
	  "Спасибо тем, кто поддерживал",
	  "Thanks to everyone who supported me"
	 ],
	 [
	  "Новый год — новые цели",
	  "New year, new goals"
	 ]
	],
	"TEAM": [
	 [
	  "Хочу найти своё место в системе",
	  "Want to find my place in the system"
	 ],
	 [
	  "Пора выстроить взаимодействие",
	  "Time to build coordination"
	 ],
	 [
	  "Хочу заслужить доверие напарников",
	  "Want to earn teammates' trust"
	 ],
	 [
	  "Начинаю с работы над своей ролью",
	  "Starting with work on my role"
	 ]
	],
	"FREE": [
	 [
	  "Буду искать подходящую возможность",
	  "Looking for the right opportunity"
	 ],
	 [
	  "Хочу подготовиться к следующей главе",
	  "Want to prepare for the next chapter"
	 ],
	 [
	  "Пока сосредоточусь на личном прогрессе",
	  "Focusing on personal progress for now"
	 ],
	 [
	  "Не хочу торопить выбор",
	  "Don't want to rush the choice"
	 ]
	]
}

# Explicit permanent allocations, unique within catalog category and role.
# Do not renumber old identities if a future roster expansion adds players.
