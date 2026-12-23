extends RefCounted

const DATA = [
	{
	  "name": "Pure",
	  "role": "ENTRY",
	  "base": 53,
	  "seed_elo": 1600,
	  "age": 22,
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
	  "schedule_profile": "DOTA_PRO",
	  "life_preferences": {
	    "FACEIT": 0.72,
	    "TRAIN": 0.92,
	    "TEAM": 0.66,
	    "AIM": 0.97,
	    "DM": 0.78,
	    "REST": 1.04,
	    "OTHER": 1.82
	  },
	  "media_traits": [
	    "AMBITIOUS",
	    60,
	    58,
	    92
	  ],
	  "media_goal": [
	    "Научиться открывать раунды без лишних смертей",
	    "Open rounds without unnecessary deaths"
	  ],
	  "legend_stats": {
	    "start": [
	      58,
	      61,
	      51,
	      55,
	      55,
	      56,
	      52,
	      43,
	      48,
	      59
	    ],
	    "caps": [
	      82,
	      86,
	      76,
	      80,
	      81,
	      82,
	      77,
	      69,
	      74,
	      85
	    ],
	    "maps": [
	      57,
	      49,
	      52,
	      44,
	      55
	    ],
	    "consistency": 52,
	    "potential": 81,
	    "style": "Резкий первый контакт с расчётом риска"
	  },
	  "ru": "Профессиональный игрок Dota 2 с опытом на кор-позициях. В игровой модели ищет первый контакт, но должен научиться ограничивать риск. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Dota 2 core player. His fictional CS version seeks opening duels and must learn to manage risk. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Йо, есть время на одну?",
	        "Привет, какой сервер?"
	      ],
	      "en": [
	        "Yo, room for an entry?",
	        "Hi, are we grinding ranked?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Выхожу первым под флеш, трейд рядом.",
	        "Если не пошло, меняем выход, не повторяем."
	      ],
	      "en": [
	        "Give me a flash and follow the trade.",
	        "Let's take space instead of waiting."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, разминку уже сделал.",
	        "Залетаю, если сразу стартуем."
	      ],
	      "en": [
	        "I'm in, let's start fast.",
	        "Sure, after my aim warm-up."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня плотные праки, пас.",
	        "Надо отдохнуть перед серией."
	      ],
	      "en": [
	        "Main practice first today.",
	        "Not free for a whole map."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Играю скрим по Доте.",
	        "Разбираю линию, отвечу позже."
	      ],
	      "en": [
	        "In team practice.",
	        "Preparing for the next series."
	      ]
	    }
	  }
	},
	{
	  "name": "Nightfall",
	  "role": "AWP",
	  "base": 52,
	  "seed_elo": 1550,
	  "age": 24,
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
	  "schedule_profile": "DOTA_PRO",
	  "life_preferences": {
	    "FACEIT": 0.58,
	    "TRAIN": 0.91,
	    "TEAM": 0.65,
	    "AIM": 0.87,
	    "DM": 0.61,
	    "REST": 1.15,
	    "OTHER": 1.83
	  },
	  "media_traits": [
	    "RESERVED",
	    83,
	    47,
	    84
	  ],
	  "media_goal": [
	    "Стабильно удерживать ключевые линии с AWP",
	    "Hold key angles consistently with the AWP"
	  ],
	  "legend_stats": {
	    "start": [
	      57,
	      62,
	      43,
	      49,
	      57,
	      59,
	      61,
	      47,
	      44,
	      58
	    ],
	    "caps": [
	      80,
	      85,
	      66,
	      74,
	      82,
	      83,
	      85,
	      71,
	      68,
	      82
	    ],
	    "maps": [
	      53,
	      48,
	      47,
	      58,
	      49
	    ],
	    "consistency": 65,
	    "potential": 79,
	    "style": "Контроль углов и экономия ресурсов"
	  },
	  "ru": "Профессиональный кор-игрок Dota 2. В вымышленном CS предпочитает дисциплинированные позиции и сохранение дорогого оружия. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Dota 2 core player. His fictional CS profile favors disciplined angles and preserving expensive equipment. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет. Карта какая?",
	        "Здорово, есть место под авика?"
	      ],
	      "en": [
	        "Hi, do you have an AWP slot?",
	        "Hey, what's the map pool?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Угол держу, не мешайте перекрёстке.",
	        "Сохраняем авик, если раунд уже не вытянуть."
	      ],
	      "en": [
	        "I'll hold the angle; don't expose it.",
	        "Wait for information before the repeek."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Готов, одна карта до тренировки.",
	        "Залетаю, если роли распределены."
	      ],
	      "en": [
	        "Sure, time for one map.",
	        "I'm in if we can warm up first."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Пас, сегодня длинный командный день.",
	        "Не буду играть без разминки, завтра."
	      ],
	      "en": [
	        "Busy with team practice today.",
	        "I'll skip and recover."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На праке, позже.",
	        "Сейчас разбираем экономику в Доте."
	      ],
	      "en": [
	        "Reviewing my positioning.",
	        "In a Dota practice session."
	      ]
	    }
	  }
	},
	{
	  "name": "No[o]ne",
	  "role": "RIFLER",
	  "base": 57,
	  "seed_elo": 1800,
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
	  "schedule_profile": "DOTA_PRO",
	  "life_preferences": {
	    "FACEIT": 0.69,
	    "TRAIN": 0.95,
	    "TEAM": 0.73,
	    "AIM": 0.96,
	    "DM": 0.68,
	    "REST": 1.11,
	    "OTHER": 1.8
	  },
	  "media_traits": [
	    "COMPETITIVE",
	    76,
	    60,
	    90
	  ],
	  "media_goal": [
	    "Достичь уровня десять за счёт стабильной игры на миде карт",
	    "Reach level ten through consistent mid-map control"
	  ],
	  "legend_stats": {
	    "start": [
	      60,
	      60,
	      57,
	      55,
	      58,
	      65,
	      60,
	      52,
	      55,
	      63
	    ],
	    "caps": [
	      84,
	      83,
	      81,
	      79,
	      82,
	      88,
	      84,
	      76,
	      79,
	      86
	    ],
	    "maps": [
	      61,
	      54,
	      53,
	      49,
	      56
	    ],
	    "consistency": 65,
	    "potential": 83,
	    "style": "Контроль пространства и чтение соперника"
	  },
	  "ru": "Известный мидер Dota 2, участвовал в Dota-квалификациях на FACEIT. Это не подтверждает CS2 ELO. В игровой версии контролирует центральные позиции и адаптирует план по ходу матча. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Established Dota 2 midlaner who has participated in Dota qualifiers on FACEIT; that does not verify CS2 Elo. His fictional CS profile emphasizes mid control and adaptation. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, кто коллит сегодня?",
	        "Йо, что по маппулу?"
	      ],
	      "en": [
	        "Hey, got a serious stack?",
	        "Hi, let's check the veto."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Заберу мид, дайте короткую инфу.",
	        "Считайте их ротацию, не спешите на плент."
	      ],
	      "en": [
	        "They're rotating early; use the gap.",
	        "Keep the economy together and adapt."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, окно до следующего прака.",
	        "Принимаю, если играем собранно."
	      ],
	      "en": [
	        "Sure, let's play a focused series.",
	        "Invite me if the team is ready."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня по Доте квалификация, не могу.",
	        "Пас, перенесём на свободный день."
	      ],
	      "en": [
	        "Dota schedule today, sorry.",
	        "Not enough time for a full game."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Командный разбор, потом отвечу.",
	        "Сейчас занят драфтом."
	      ],
	      "en": [
	        "In a team session.",
	        "Reviewing the last match."
	      ]
	    }
	  }
	},
	{
	  "name": "Resolut1on",
	  "role": "RIFLER",
	  "base": 51,
	  "seed_elo": 1500,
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
	    "FACEIT": 0.72,
	    "TRAIN": 0.86,
	    "TEAM": 0.98,
	    "AIM": 0.69,
	    "DM": 0.52,
	    "REST": 1.14,
	    "OTHER": 1.38
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    85,
	    72,
	    78
	  ],
	  "media_goal": [
	    "Собрать универсальный стак с заменяемыми ролями",
	    "Build a versatile stack with flexible roles"
	  ],
	  "legend_stats": {
	    "start": [
	      50,
	      51,
	      52,
	      49,
	      50,
	      62,
	      58,
	      55,
	      61,
	      55
	    ],
	    "caps": [
	      72,
	      74,
	      76,
	      73,
	      74,
	      84,
	      81,
	      79,
	      85,
	      80
	    ],
	    "maps": [
	      51,
	      53,
	      50,
	      47,
	      54
	    ],
	    "consistency": 62,
	    "potential": 77,
	    "style": "Гибкость ролей и адаптация состава"
	  },
	  "ru": "Участник крупных турниров Dota 2 с опытом разных кор-ролей. Игровая версия переносит гибкость в CS и учится играть с разными составами. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Dota 2 tournament veteran with experience in multiple core roles. His fictional CS version brings that flexibility to changing lineups. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, кого не хватает в составе?",
	        "Здорово, могу подстроиться под роль."
	      ],
	      "en": [
	        "Hey, what role do you need?",
	        "Hi, room for a flexible rifle?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Если надо, сменю позицию на второй половине.",
	        "Сначала найдём рабочую связку, потом ускоримся."
	      ],
	      "en": [
	        "I'll fill the gap on this side.",
	        "Switch positions if the setup fails."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, готов закрыть свободную роль.",
	        "Принимаю, если состав уже собран."
	      ],
	      "en": [
	        "Sure, I'll adapt to the stack.",
	        "I'm in for a couple of maps."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня дела по Доте, перенесём.",
	        "Пас, лучше сыграть полноценную серию позже."
	      ],
	      "en": [
	        "Other commitments today.",
	        "Let's play on a free evening."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На обсуждении формата лиги.",
	        "Разбираю командные моменты, позже."
	      ],
	      "en": [
	        "Working on another session.",
	        "Busy reviewing a game."
	      ]
	    }
	  }
	},
	{
	  "name": "RodjER",
	  "role": "SUPPORT",
	  "base": 49,
	  "seed_elo": 1400,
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
	    "FACEIT": 0.7,
	    "TRAIN": 0.79,
	    "TEAM": 1.04,
	    "AIM": 0.49,
	    "DM": 0.43,
	    "REST": 1.19,
	    "OTHER": 1.35
	  },
	  "media_traits": [
	    "LOYAL",
	    87,
	    77,
	    73
	  ],
	  "media_goal": [
	    "Вырастить сыгранность постоянной пары",
	    "Develop reliable synergy with a regular partner"
	  ],
	  "legend_stats": {
	    "start": [
	      41,
	      45,
	      46,
	      47,
	      48,
	      58,
	      57,
	      64,
	      68,
	      49
	    ],
	    "caps": [
	      65,
	      69,
	      71,
	      72,
	      73,
	      81,
	      82,
	      86,
	      88,
	      75
	    ],
	    "maps": [
	      48,
	      52,
	      47,
	      50,
	      46
	    ],
	    "consistency": 60,
	    "potential": 76,
	    "style": "Поддержка инициативы и своевременные размены"
	  },
	  "ru": "Известен карьерой саппорта Dota 2. Игровой персонаж создаёт пространство гранатами и ценит надёжных напарников. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Dota 2 support veteran. His fictional CS character creates space with utility and values dependable partners. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Здарова, кто на первом контакте?",
	        "Привет, есть место в паре?"
	      ],
	      "en": [
	        "Hi, need flashes and trades?",
	        "Hey, can I play support?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Подкину флеш, сразу выходи.",
	        "Не отрывайся далеко, разменяем друг друга."
	      ],
	      "en": [
	        "I'll set up the entry and cover the retreat.",
	        "Don't split the team without information."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, прикрою на твоей позиции.",
	        "Залетаю, если играем вместе."
	      ],
	      "en": [
	        "Sure, let's play together.",
	        "I'm in if we agree on the setup."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня стрим по Доте, не успею.",
	        "Пас, нужен отдых после сессии."
	      ],
	      "en": [
	        "Busy today, let's reschedule.",
	        "Need some rest first."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На разборе саппортов.",
	        "Сейчас в эфире, позже."
	      ],
	      "en": [
	        "Preparing a stream.",
	        "Reviewing a team session."
	      ]
	    }
	  }
	},
	{
	  "name": "9pasha",
	  "role": "IGL",
	  "base": 48,
	  "seed_elo": 1350,
	  "age": 34,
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
	    "FACEIT": 0.69,
	    "TRAIN": 0.68,
	    "TEAM": 0.94,
	    "AIM": 0.46,
	    "DM": 0.39,
	    "REST": 1.28,
	    "OTHER": 1.29
	  },
	  "media_traits": [
	    "CALM",
	    89,
	    83,
	    70
	  ],
	  "media_goal": [
	    "Выиграть любительский кубок стабильным составом",
	    "Win an amateur cup with a stable lineup"
	  ],
	  "legend_stats": {
	    "start": [
	      40,
	      43,
	      43,
	      45,
	      46,
	      61,
	      59,
	      54,
	      71,
	      51
	    ],
	    "caps": [
	      62,
	      66,
	      67,
	      68,
	      70,
	      83,
	      82,
	      78,
	      89,
	      75
	    ],
	    "maps": [
	      47,
	      50,
	      48,
	      51,
	      45
	    ],
	    "consistency": 64,
	    "potential": 75,
	    "style": "Спокойное руководство и стабилизация команды"
	  },
	  "ru": "Ветеран профессиональной Dota 2, известный опытом офлейна. В игровой версии спокойно руководит стаком и старается сохранять командный темп. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Dota 2 offlane veteran. His fictional CS character leads a stack calmly and maintains a sustainable team pace. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, мужики, что по катке?",
	        "Здорово, без суеты соберёмся."
	      ],
	      "en": [
	        "Hey, let's put together a proper stack.",
	        "Hi, who's calling tonight?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Давайте простой раунд с понятным планом.",
	        "Не разваливаемся после одного проигрыша."
	      ],
	      "en": [
	        "Keep the buy coordinated, no solo pushes.",
	        "We can win this by playing the map."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, сыграем в удовольствие и по делу.",
	        "Принимаю, если не до утра."
	      ],
	      "en": [
	        "Sure, let's play a calm series.",
	        "Invite me when everyone's ready."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня выходной от рейтинга.",
	        "Пас, сначала закончу эфир."
	      ],
	      "en": [
	        "Not tonight, other plans.",
	        "Let's find time on the weekend."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас занят Дотой.",
	        "Отвечу после стрима."
	      ],
	      "en": [
	        "Busy with Dota content.",
	        "Reviewing a match."
	      ]
	    }
	  }
	},
]
