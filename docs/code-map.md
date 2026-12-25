# Где искать код ESPORTS CAREER SIMULATOR

Входы в игру и лаунчер остались по старым путям. Рядом с большинством входных скриптов есть одноимённая папка. Если метод делегирует работу другому модулю, откройте его по пути из `preload`. В таблице пути указаны от корня проекта.

| Задача | С чего начать |
| --- | --- |
| Запуск карьеры, переходы, завершение сессии | `scripts/main/startup.gd`, `navigation.gd`, `session.gd` |
| Состояние карьеры и ссылки на контролы | `scripts/main/state.gd` |
| Пати, поиск матча и комната игрока | `scripts/main/party.gd`, `search.gd`, `room.gd` |
| Лобби FACEIT, профиль, заявки | `scripts/faceit_ui/lobby.gd`, `profile.gd`, `requests.gd` |
| Правила FACEIT и мир NPC | `scripts/faceit_rules/`, `scripts/faceit_world/`, `scripts/npc_activity/` |
| Расчёт раунда и фоновые матчи | `scripts/match_simulator.gd`, `scripts/match_simulator/combat.gd`, `scripts/live_faceit/rounds.gd` |
| LINK, переписка, календарь и лента | `scripts/link_sections/chat.gd`, `calendar.gd`, `feed.gd` |
| Дуэли и кубки AIM | Правила в `scripts/aim_hub/`, экраны в `scripts/aim_hub_ui/` |
| CYBERSHOKE, состав сервера и бой | `scripts/cybershoke/roster.gd`, `combat.gd`, интерфейс в `scripts/cybershoke_ui/` |
| Скины, обмен и объявления | `scripts/skin_market_ui/`, `scripts/skin_catalog.gd`, данные в `scripts/skins/catalog/` |
| Запись и восстановление карьеры | `scripts/save_manager.gd`, `scripts/save_manager/storage.gd` |
| Лаунчер и обновления | `launcher/app/launcher.gd`, `launcher/app/controllers/` |
| Управление в квартире | `apartment_preview/player/player.gd`, `movement.gd` |

## Точечный поиск

Например, эти команды находят объявление функции и конкретную анкету без вывода соседних записей.

```sh
git grep -n -E '^(static )?func _run_match\(' -- scripts
git grep -n -F 'NPC_0030 :=' -- scripts/biographies
```

- В `scripts/roster/` имена файлов задают включительные диапазоны числовых ID. Порядок сборки в `scripts/roster_expansion.gd` определяет ключи сохранений. Новые записи добавляются в конец. Удалённые слоты остаются на месте.
- У проверенных биографий индекс находится в `scripts/biographies/verified.gd`. У реплик матчей выпуски 15 и 16 содержат индексы по нику, тексты лежат в `scripts/match_voices/`.
- Для поиска русской подписи используйте ключ в `scripts/interface/ru.gd`. Масштаб, тема и поведение контролов остались в `scripts/interface_ui.gd`.
- Список частей каталога скинов в `scripts/skin_catalog.gd` также читает `tools/fetch_skin_art.py`. При добавлении части сохраняйте формат пути и порядок записей.
