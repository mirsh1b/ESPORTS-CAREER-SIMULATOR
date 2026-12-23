extends RefCounted

const DATA = [
	{
	  "name": "XBOCT",
	  "role": "RIFLER",
	  "base": 49,
	  "seed_elo": 1400,
	  "age": 36,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.83,
	    "TRAIN": 0.72,
	    "TEAM": 1.02,
	    "AIM": 0.52,
	    "DM": 0.45,
	    "REST": 1.18,
	    "OTHER": 1.35
	  },
	  "media_traits": [
	    "WARM",
	    72,
	    83,
	    65
	  ],
	  "media_goal": [
	    "Собрать состав ветеранов и сыграть любительский кубок",
	    "Assemble a veteran stack for an amateur cup"
	  ],
	  "legend_stats": {
	    "start": [
	      44,
	      47,
	      45,
	      43,
	      48,
	      61,
	      54,
	      46,
	      68,
	      47
	    ],
	    "caps": [
	      62,
	      66,
	      64,
	      63,
	      69,
	      79,
	      74,
	      66,
	      86,
	      67
	    ],
	    "maps": [
	      50,
	      44,
	      46,
	      40,
	      47
	    ],
	    "consistency": 63,
	    "potential": 69,
	    "style": "Опытные размены и спокойный темп"
	  },
	  "ru": "Чемпион The International 2011 в составе NAVI; известен и по работе на трансляциях. В игровой интерпретации: опытные размены и спокойный темп. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "The International 2011 champion with NAVI, also known for broadcast work. Fictional CS playstyle: veteran trades and controlled tempo. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Здарова, кто в пятёрке?",
	        "Привет, есть время на пару карт."
	      ],
	      "en": [
	        "Hey, who's up for an old-school stack?",
	        "Hi, got a rifle slot?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Давайте не терять оружие по одному.",
	        "Разменяемся и спокойно заберём точку."
	      ],
	      "en": [
	        "Play the trade, no need to rush.",
	        "Keep it simple and use the crossfire."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, если стак уже собран.",
	        "Принимаю, сыграем без суеты."
	      ],
	      "en": [
	        "Sure, happy to play a map.",
	        "Invite me once everyone's here."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня эфир, перенесём.",
	        "Пас, не хочется обрывать серию."
	      ],
	      "en": [
	        "Other plans today, maybe later.",
	        "I'll take a break tonight."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На студии, потом на связи.",
	        "Сейчас занят трансляцией."
	      ],
	      "en": [
	        "Recording a Dota segment.",
	        "Busy with an event."
	      ]
	    }
	  }
	},
	{
	  "name": "Fng",
	  "role": "IGL",
	  "base": 49,
	  "seed_elo": 1350,
	  "age": 31,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.73,
	    "TRAIN": 0.92,
	    "TEAM": 1.11,
	    "AIM": 0.49,
	    "DM": 0.42,
	    "REST": 1.17,
	    "OTHER": 1.47
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    91,
	    74,
	    77
	  ],
	  "media_goal": [
	    "Научиться вести экономику команды на протяжении всей карты",
	    "Learn to manage team economy across an entire map"
	  ],
	  "legend_stats": {
	    "start": [
	      41,
	      45,
	      44,
	      46,
	      48,
	      68,
	      62,
	      64,
	      69,
	      47
	    ],
	    "caps": [
	      63,
	      66,
	      66,
	      69,
	      71,
	      90,
	      86,
	      86,
	      90,
	      70
	    ],
	    "maps": [
	      45,
	      52,
	      54,
	      50,
	      43
	    ],
	    "consistency": 68,
	    "potential": 75,
	    "style": "Экономика и координация пятёрки"
	  },
	  "ru": "Белорусский игрок Dota 2 с опытом капитанства и игры на пятой позиции. В игровой интерпретации: экономика и координация пятёрки. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Belarusian Dota player with captain and position-five experience. Fictional CS playstyle: economy and team coordination. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, роли уже распределили?",
	        "Здорово, сначала договоримся о коллах."
	      ],
	      "en": [
	        "Hi, who's leading the team?",
	        "Hey, let's agree on a plan."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Посчитайте закуп, не форсируем вслепую.",
	        "Оставим ресурс на следующий раунд."
	      ],
	      "en": [
	        "Keep track of their economy.",
	        "Use our utility together, not one by one."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Готов, если сыграем по общему плану.",
	        "Принимаю, распределим позиции."
	      ],
	      "en": [
	        "Sure, let's play a structured game.",
	        "I'm in when the stack is assembled."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня занят разбором Доты.",
	        "Давай в другой день, время ограничено."
	      ],
	      "en": [
	        "Busy with coaching today.",
	        "Let's find another evening."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Смотрю командные повторы.",
	        "На обсуждении стратегии, позже."
	      ],
	      "en": [
	        "Reviewing a draft.",
	        "Preparing a team discussion."
	      ]
	    }
	  }
	},
	{
	  "name": "Miracle-",
	  "role": "RIFLER",
	  "base": 57,
	  "seed_elo": 1750,
	  "age": 29,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.79,
	    "TRAIN": 1.09,
	    "TEAM": 0.61,
	    "AIM": 1.12,
	    "DM": 0.84,
	    "REST": 1.18,
	    "OTHER": 1.36
	  },
	  "media_traits": [
	    "RESERVED",
	    84,
	    54,
	    88
	  ],
	  "media_goal": [
	    "Развить универсальную стрельбу на разных дистанциях",
	    "Develop versatile rifle play at different ranges"
	  ],
	  "legend_stats": {
	    "start": [
	      61,
	      60,
	      54,
	      57,
	      61,
	      64,
	      60,
	      47,
	      49,
	      65
	    ],
	    "caps": [
	      85,
	      84,
	      78,
	      81,
	      85,
	      86,
	      84,
	      72,
	      74,
	      89
	    ],
	    "maps": [
	      58,
	      52,
	      54,
	      47,
	      55
	    ],
	    "consistency": 65,
	    "potential": 84,
	    "style": "Точные размены и адаптация в меньшинстве"
	  },
	  "ru": "Чемпион The International 2017 в составе Team Liquid. В игровой интерпретации: точные размены и адаптация в меньшинстве. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "The International 2017 champion with Team Liquid. Fictional CS playstyle: precise trades and adaptation when outnumbered. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, есть место под рифлера?",
	        "Здорово, какую карту играем?"
	      ],
	      "en": [
	        "Hey, got room for a rifle?",
	        "Hi, want to play a few maps?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Подожду инфу и сыграю на размен.",
	        "Не отдаём преимущество, держим углы."
	      ],
	      "en": [
	        "I'll cover the gap and trade.",
	        "Let's adjust our positioning next round."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Готов, если есть время закончить карту.",
	        "Го, зайду после разминки."
	      ],
	      "en": [
	        "Sure, send the invite.",
	        "I'm in for a focused session."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня нужен отдых от игр.",
	        "Перенесём, у меня другие планы."
	      ],
	      "en": [
	        "Other commitments today.",
	        "Taking a proper break now."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас тренирую механику.",
	        "На разборе, напишу позже."
	      ],
	      "en": [
	        "Reviewing my game.",
	        "Busy with Dota practice."
	      ]
	    }
	  }
	},
	{
	  "name": "Arteezy",
	  "role": "ENTRY",
	  "base": 58,
	  "seed_elo": 1850,
	  "age": 30,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.98,
	    "TRAIN": 0.93,
	    "TEAM": 0.69,
	    "AIM": 1.15,
	    "DM": 0.96,
	    "REST": 1.07,
	    "OTHER": 1.28
	  },
	  "media_traits": [
	    "COMPETITIVE",
	    69,
	    70,
	    87
	  ],
	  "media_goal": [
	    "Дойти до личного рекорда ELO через стабильные первые дуэли",
	    "Reach a personal Elo record through consistent opening duels"
	  ],
	  "legend_stats": {
	    "start": [
	      63,
	      65,
	      51,
	      59,
	      61,
	      57,
	      56,
	      45,
	      55,
	      63
	    ],
	    "caps": [
	      85,
	      87,
	      74,
	      82,
	      84,
	      79,
	      79,
	      69,
	      79,
	      85
	    ],
	    "maps": [
	      60,
	      54,
	      45,
	      49,
	      56
	    ],
	    "consistency": 59,
	    "potential": 83,
	    "style": "Контроль пространства и быстрый трейд"
	  },
	  "ru": "Известный керри Dota 2, выступавший за Evil Geniuses и Team Secret. В игровой интерпретации: контроль пространства и быстрый трейд. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Renowned Dota carry who played for Evil Geniuses and Team Secret. Fictional CS playstyle: space control and fast trades. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, погнали на рейтинг?",
	        "Йо, сколько нас в лобби?"
	      ],
	      "en": [
	        "Hey, anyone grinding ranked?",
	        "Yo, room for an entry?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Заберу пространство, идите на трейд.",
	        "Не давайте им бесплатно занять мид."
	      ],
	      "en": [
	        "I'll take the opening fight with a flash.",
	        "Let's trade instead of giving away picks."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, если быстро соберёмся.",
	        "Я готов, кидай инвайт."
	      ],
	      "en": [
	        "Sure, let's queue now.",
	        "I'm in after warm-up."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня стрим другого формата.",
	        "Пас, уже отыграл достаточно."
	      ],
	      "en": [
	        "Dota session today, can't join.",
	        "I'll play later when I'm fresh."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас в эфире Дота.",
	        "Заканчиваю сессию, позже."
	      ],
	      "en": [
	        "In a game right now.",
	        "Finishing a practice block."
	      ]
	    }
	  }
	},
	{
	  "name": "N0tail",
	  "role": "IGL",
	  "base": 51,
	  "seed_elo": 1500,
	  "age": 33,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.72,
	    "TRAIN": 0.85,
	    "TEAM": 1.24,
	    "AIM": 0.49,
	    "DM": 0.42,
	    "REST": 1.19,
	    "OTHER": 1.42
	  },
	  "media_traits": [
	    "WARM",
	    90,
	    92,
	    82
	  ],
	  "media_goal": [
	    "Построить стабильную пятёрку с хорошей коммуникацией",
	    "Build a stable five-player team with good communication"
	  ],
	  "legend_stats": {
	    "start": [
	      43,
	      47,
	      46,
	      48,
	      52,
	      68,
	      65,
	      63,
	      75,
	      50
	    ],
	    "caps": [
	      65,
	      69,
	      68,
	      71,
	      76,
	      89,
	      87,
	      85,
	      94,
	      74
	    ],
	    "maps": [
	      50,
	      54,
	      53,
	      47,
	      49
	    ],
	    "consistency": 68,
	    "potential": 79,
	    "style": "Командная атмосфера и адаптивные коллы"
	  },
	  "ru": "Сооснователь OG и двукратный чемпион The International. В игровой интерпретации: командная атмосфера и адаптивные коллы. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "OG co-founder and two-time The International champion. Fictional CS playstyle: team morale and adaptive calls. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет! Как настроение у команды?",
	        "Здорово, играем вместе?"
	      ],
	      "en": [
	        "Hey, let's get a team together.",
	        "Hi, anyone need a captain?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Спокойно, сыграем следующий раунд сообща.",
	        "Выберем план, который всем удобен."
	      ],
	      "en": [
	        "Keep the comms clear and support each other.",
	        "Reset, we still have a plan."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, командная игра — самое то.",
	        "Принимаю, если никто не спешит."
	      ],
	      "en": [
	        "Sure, happy to join the stack.",
	        "I'm in for a coordinated map."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня другие командные дела.",
	        "Давай завтра, всем нужен отдых."
	      ],
	      "en": [
	        "Other team duties today.",
	        "Let's plan a better time."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас обсуждаю состав.",
	        "На встрече, позже отвечу."
	      ],
	      "en": [
	        "Working on a Dota project.",
	        "In a team discussion."
	      ]
	    }
	  }
	},
	{
	  "name": "Topson",
	  "role": "ENTRY",
	  "base": 54,
	  "seed_elo": 1600,
	  "age": 28,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.76,
	    "TRAIN": 1.12,
	    "TEAM": 0.67,
	    "AIM": 0.91,
	    "DM": 0.74,
	    "REST": 1.18,
	    "OTHER": 1.47
	  },
	  "media_traits": [
	    "AMBITIOUS",
	    75,
	    59,
	    88
	  ],
	  "media_goal": [
	    "Разработать несколько нестандартных выходов без потери стабильности",
	    "Develop unconventional executes without sacrificing consistency"
	  ],
	  "legend_stats": {
	    "start": [
	      55,
	      57,
	      50,
	      55,
	      58,
	      65,
	      61,
	      51,
	      51,
	      58
	    ],
	    "caps": [
	      80,
	      82,
	      75,
	      80,
	      82,
	      89,
	      86,
	      76,
	      76,
	      82
	    ],
	    "maps": [
	      52,
	      49,
	      55,
	      46,
	      57
	    ],
	    "consistency": 56,
	    "potential": 83,
	    "style": "Экспериментальные выходы и неожиданные тайминги"
	  },
	  "ru": "Двукратный чемпион The International, известный выступлениями на центральной линии OG. В игровой интерпретации: экспериментальные выходы и неожиданные тайминги. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Two-time The International champion known for playing mid for OG. Fictional CS playstyle: experimental executes and unexpected timings. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, проверим новую идею?",
	        "Здорово, есть интересная карта?"
	      ],
	      "en": [
	        "Hey, want to try a new idea?",
	        "Hi, got an interesting map?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Попробую другой тайминг, прикрой.",
	        "Не повторяемся, поменяем маршрут."
	      ],
	      "en": [
	        "I'll try a different timing; cover me.",
	        "Change the route, don't repeat ourselves."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, хочу проверить пару выходов.",
	        "Принимаю, если готовы экспериментировать."
	      ],
	      "en": [
	        "Sure, I want to test a few executes.",
	        "I'm in if you're up for experiments."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня другие планы, перенесём.",
	        "Пас, сначала закончу свою тренировку."
	      ],
	      "en": [
	        "Other plans today, let's reschedule.",
	        "Pass, need to finish practice."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас изучаю новые варианты.",
	        "Занят разбором игры, позже."
	      ],
	      "en": [
	        "Exploring new setups.",
	        "Reviewing a game, later."
	      ]
	    }
	  }
	},
]
