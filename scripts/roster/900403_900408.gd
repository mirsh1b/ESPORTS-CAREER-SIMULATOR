extends RefCounted

const DATA = [
	{
	  "name": "Хасбик",
	  "role": "SUPPORT",
	  "base": 32,
	  "seed_elo": 650,
	  "age": 23,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Развлекательный блогер",
	  "occupation_label_en": "Entertainment creator",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.78,
	    "TRAIN": 0.65,
	    "TEAM": 0.9,
	    "AIM": 0.63,
	    "DM": 0.54,
	    "REST": 1.13,
	    "OTHER": 1.37
	  },
	  "media_traits": [
	    "IMPULSIVE",
	    52,
	    86,
	    67
	  ],
	  "media_goal": [
	    "Освоить поддержку на всех картах и найти надёжного напарника",
	    "Learn support on every map and find a reliable teammate."
	  ],
	  "legend_stats": {
	    "start": [
	      30,
	      35,
	      28,
	      30,
	      31,
	      33,
	      37,
	      40,
	      52,
	      34
	    ],
	    "caps": [
	      58,
	      65,
	      55,
	      56,
	      60,
	      62,
	      68,
	      72,
	      76,
	      66
	    ],
	    "maps": [
	      33,
	      36,
	      29,
	      30,
	      32
	    ],
	    "consistency": 36,
	    "potential": 62,
	    "style": "Быстрая коммуникация и помощь на выходе"
	  },
	  "ru": "Игровой Хасбик участвует в коротких любительских сессиях между съёмками. Яркие реакции сочетаются с желанием научиться командной поддержке и полезной раскидке, а прогресс зависит от практики. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Hasbik joins short amateur sessions between shoots. Expressive reactions accompany a goal of learning support and useful utility; practice determines progress. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, кто сегодня играет?",
	        "Здорово, какую карту берём?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Я с флешкой, скажи когда кидать.",
	        "Не оставляй меня одного на точке."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, давай одну хорошую катку.",
	        "Принимаю, зови остальных."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня занят съёмкой, не успею.",
	        "Пас, хочу отдохнуть."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Снимаю ролик, позже отвечу.",
	        "Сейчас не за компьютером."
	      ]
	    }
	  }
	},
	{
	  "name": "Евгений Понасенков",
	  "role": "IGL",
	  "base": 47,
	  "seed_elo": 1300,
	  "age": 44,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Публицист и ведущий",
	  "occupation_label_en": "Writer and presenter",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.72,
	    "TRAIN": 1.07,
	    "TEAM": 1.02,
	    "AIM": 0.52,
	    "DM": 0.45,
	    "REST": 1.15,
	    "OTHER": 1.35
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    91,
	    56,
	    87
	  ],
	  "media_goal": [
	    "Выиграть серию на трёх картах за счёт тактических решений",
	    "Win a three-map series through tactical adjustments."
	  ],
	  "legend_stats": {
	    "start": [
	      38,
	      36,
	      39,
	      35,
	      43,
	      64,
	      58,
	      57,
	      66,
	      48
	    ],
	    "caps": [
	      60,
	      57,
	      63,
	      59,
	      68,
	      87,
	      82,
	      82,
	      88,
	      74
	    ],
	    "maps": [
	      46,
	      54,
	      49,
	      53,
	      45
	    ],
	    "consistency": 59,
	    "potential": 75,
	    "style": "Чтение соперника и тактическая перестройка"
	  },
	  "ru": "Вымышленный Понасенков подходит к матчам как к интеллектуальному состязанию. Он предпочитает разбирать чужие решения, объяснять собственные коллы и менять тактику по ходу карты, совмещая игры с подготовкой выступлений. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Ponasenkov treats matches as intellectual contests. He reviews opponents, explains calls and adapts tactics while preparing his own public appearances. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Добрый день. Начнём с анализа.",
	        "Приветствую, кто подготовил план?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Переиграем их за счёт информации.",
	        "Не повторяйте схему, которую они прочитали."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Согласен, распределим роли заранее.",
	        "Принимаю, если разберём карты."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня готовлю выступление.",
	        "Пас, нужен полноценный разбор."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Занят текстом, отвечу позже.",
	        "Сейчас запись программы."
	      ]
	    }
	  }
	},
	{
	  "name": "Никита Литвинков",
	  "role": "SUPPORT",
	  "base": 28,
	  "seed_elo": 500,
	  "age": 34,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Развлекательный блогер",
	  "occupation_label_en": "Entertainment creator",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.55,
	    "TRAIN": 0.91,
	    "TEAM": 0.85,
	    "AIM": 0.58,
	    "DM": 0.52,
	    "REST": 1.29,
	    "OTHER": 1.17
	  },
	  "media_traits": [
	    "WARM",
	    80,
	    72,
	    58
	  ],
	  "media_goal": [
	    "Подняться с новичка до уверенного пятого уровня FACEIT",
	    "Grow from beginner to a confident FACEIT level five player."
	  ],
	  "legend_stats": {
	    "start": [
	      24,
	      27,
	      24,
	      28,
	      28,
	      31,
	      32,
	      37,
	      46,
	      26
	    ],
	    "caps": [
	      52,
	      56,
	      52,
	      57,
	      57,
	      61,
	      64,
	      70,
	      73,
	      58
	    ],
	    "maps": [
	      28,
	      31,
	      26,
	      25,
	      27
	    ],
	    "consistency": 33,
	    "potential": 59,
	    "style": "Неторопливое освоение гранат"
	  },
	  "ru": "Игровой Литвинков начинает с небольшого рейтинга и учится простым разменам, гранатам и маршрутам. Предпочитает короткие спокойные сессии, постепенно расширяя маппул и приобретая опыт вместе с командой. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Litvinkov starts at a low rating and learns basic trades, utility and routes. Short relaxed sessions help him gradually expand his map pool and gain team experience. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, что у нас по карте?",
	        "Здорово, я ещё учусь."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Мне бы сначала гранаты освоить.",
	        "Давайте вместе, без спешки."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, если поможете с позициями.",
	        "Да, сыграю пару раундов разминки."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня пас, завтра попробуем.",
	        "Пока хочу потренироваться отдельно."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Отошёл по делам, позже напишу.",
	        "Сейчас занят, вернусь вечером."
	      ]
	    }
	  }
	},
	{
	  "name": "Александр Пистолетов",
	  "role": "RIFLER",
	  "base": 35,
	  "seed_elo": 750,
	  "age": 56,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Музыкант и исполнитель",
	  "occupation_label_en": "Musician and performer",
	  "schedule_profile": "MUSIC",
	  "life_preferences": {
	    "FACEIT": 0.55,
	    "TRAIN": 0.64,
	    "TEAM": 0.85,
	    "AIM": 0.59,
	    "DM": 0.45,
	    "REST": 1.22,
	    "OTHER": 1.53
	  },
	  "media_traits": [
	    "WARM",
	    71,
	    88,
	    59
	  ],
	  "media_goal": [
	    "Собрать дружеский стак и сыграть первый медийный турнир",
	    "Form a friendly squad and play a first creator tournament."
	  ],
	  "legend_stats": {
	    "start": [
	      34,
	      32,
	      36,
	      35,
	      37,
	      35,
	      37,
	      33,
	      58,
	      38
	    ],
	    "caps": [
	      58,
	      56,
	      61,
	      60,
	      61,
	      60,
	      64,
	      59,
	      79,
	      63
	    ],
	    "maps": [
	      38,
	      36,
	      32,
	      35,
	      34
	    ],
	    "consistency": 40,
	    "potential": 62,
	    "style": "Размены и нестандартные командные идеи"
	  },
	  "ru": "В игровой версии Пистолетов чередует музыкальную работу с дружескими матчами. Предпочитает держаться рядом с командой, искать необычные решения и развивать стрельбу без обязательного стремления в профессиональную сцену. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Pistoletov alternates music work with friendly matches. He focuses on staying near teammates, unusual solutions and improving aim without a guaranteed professional career. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, команда, куда сегодня плывём?",
	        "На связи, капитан уже есть?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Держимся вместе, не теряем строй.",
	        "Я рядом, готов на размен."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, если есть время до студии.",
	        "Принимаю, собираем экипаж."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня репетиция, перенесём.",
	        "Пас, концертные дела."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На записи музыки, позже.",
	        "Сейчас репетирую."
	      ]
	    }
	  }
	},
	{
	  "name": "Бэбэй",
	  "role": "RIFLER",
	  "base": 56,
	  "seed_elo": 1750,
	  "age": 31,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Стример и видеоблогер",
	  "occupation_label_en": "Streamer and video creator",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 1.32,
	    "TRAIN": 1.03,
	    "TEAM": 0.82,
	    "AIM": 1.07,
	    "DM": 0.92,
	    "REST": 0.89,
	    "OTHER": 1.16
	  },
	  "media_traits": [
	    "COMPETITIVE",
	    65,
	    64,
	    86
	  ],
	  "media_goal": [
	    "Закрепиться выше 2000 ELO без искусственных бонусов",
	    "Establish a rating above 2000 ELO without artificial boosts."
	  ],
	  "legend_stats": {
	    "start": [
	      58,
	      60,
	      57,
	      54,
	      60,
	      54,
	      55,
	      46,
	      55,
	      60
	    ],
	    "caps": [
	      79,
	      82,
	      79,
	      75,
	      82,
	      76,
	      78,
	      68,
	      76,
	      82
	    ],
	    "maps": [
	      59,
	      54,
	      50,
	      52,
	      55
	    ],
	    "consistency": 57,
	    "potential": 78,
	    "style": "Самостоятельный гринд и точные размены"
	  },
	  "ru": "Вымышленный Бэбэй совмещает стримы с длительными соревновательными сериями. Делает ставку на самостоятельную стрельбу, размены и анализ ошибок, однако накопленная усталость ограничивает качество игры. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Bebey combines streams with long competitive sessions. Aim, trades and reviewing mistakes drive progress, while accumulated fatigue can reduce performance. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Йо, есть стак на пару карт?",
	        "Привет, какой сегодня пул?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Давай без соло-пиков, играем трейд.",
	        "Ещё раз разберём этот выход."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Залетаю, если слот свободен.",
	        "Го, я уже размялся."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня закончил серию, пас.",
	        "Перенесём, надо восстановиться."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "В эфире другой игры, позже.",
	        "Сейчас разбираю матч."
	      ]
	    }
	  }
	},
	{
	  "name": "Богдан Лисевский",
	  "role": "SUPPORT",
	  "base": 39,
	  "seed_elo": 950,
	  "age": 34,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Комик и ведущий",
	  "occupation_label_en": "Comedian and presenter",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.63,
	    "TRAIN": 0.76,
	    "TEAM": 0.98,
	    "AIM": 0.46,
	    "DM": 0.38,
	    "REST": 1.19,
	    "OTHER": 1.37
	  },
	  "media_traits": [
	    "RESERVED",
	    84,
	    74,
	    65
	  ],
	  "media_goal": [
	    "Создать сыгранный дуэт и освоить ретейки с утилити",
	    "Build a coordinated duo and master utility-based retakes."
	  ],
	  "legend_stats": {
	    "start": [
	      34,
	      36,
	      33,
	      35,
	      40,
	      49,
	      44,
	      48,
	      59,
	      39
	    ],
	    "caps": [
	      58,
	      60,
	      57,
	      60,
	      65,
	      72,
	      69,
	      75,
	      81,
	      63
	    ],
	    "maps": [
	      39,
	      45,
	      41,
	      38,
	      42
	    ],
	    "consistency": 48,
	    "potential": 67,
	    "style": "Спокойное удержание и неожиданные коллы"
	  },
	  "ru": "Игровой Лисевский переносит спокойную комедийную подачу в командные диалоги. Он выбирает поддерживающую роль, задаёт необычные вопросы о тактике и совершенствует удержание позиции между съёмками. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Lisevskiy brings understated comedy to team dialogue. He chooses support, asks unusual tactical questions and practices holding positions between shoots. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет. А у нашего плана есть план?",
	        "Здравствуйте, вопрос по закупу имеется."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Если все пошли на А, кто разговаривает с Б?",
	        "Подожду гранату, потом уже будем драматизировать."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Да, мне подходит эта идея.",
	        "Принимаю, проверим гипотезу в матче."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня съёмка, гипотезу отложим.",
	        "Пас, сегодня без экспериментов."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Записываю интервью, позже отвечу.",
	        "Сейчас занят вопросами вне игры."
	      ]
	    }
	  }
	},
]
