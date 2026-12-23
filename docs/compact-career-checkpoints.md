# Compact career checkpoints

Desktop builds use independent 1.5 Mi-character Zstandard frames for NRZ3
player rows. Other sections retain 512 Ki-character frames by default.
The optional `compact_careers` export also widens ordinary sections and
selects compression level 8 instead of 6. Indexed match pages retain their
original boundaries. NRZ3 requires a large roster and a valid observer
dictionary, which can be empty. Older plain JSON and NRZ1/2/3 saves remain
readable. The primary and backup are each self-contained.

NPC development and form producers seal individual history samples. Always
replace the full row to correct a day. Active stats and the timeline arrays
are still editable. Only the private loader converts validated JSON samples
into sealed, string-keyed dictionaries. Unknown nested data stays on the
deep-copy path. The reader joins preparation jobs even on a failed checksum.

Run `tests/career_history_storage_test.gd` for a file-only measurement with
128 profiles and 35 or 525 samples each. Snapshot bytes report the delta in
Godot static memory while the snapshot is held. Load time includes preparing
history for future saves. This fixture does not measure a calendar day.

For a **disposable** editor QA project only, its `override.cfg` can emulate the
export feature at engine startup (do not overwrite an existing user override):

```ini
[career_storage]
dense_frames=true
[compression]
formats/zstd/compression_level=8
```

Compare against the same source with no override, using the same closed input
career copied to each arm. Measure primary bytes, independent prior backup,
readability with the previous reader, read + normalization, durable exit, and
peak memory. Never compare the input slot size with a newly settled exit as an
A/B. Current sidecars are optional accelerators, not sources of career state.

## Загрузка длинной истории NPC, 23 декабря 2026 года

При открытии слота NRZ3 на компьютерах с четырьмя и более логическими ядрами
загрузчик разбирает до трёх независимых групп профилей одновременно. Очередь
принимает фрагменты до 2 МиБ каждый. Это ограничение входных байтов, память
для разбора JSON и словарей учитывается отдельно. Читатель забирает группы по
порядку и дожидается работников даже при повреждении файла. Крупные фрагменты,
веб-версия и проверка слота по имени используют прежний путь. Запись NRZ3
и контрольные суммы не изменились.

Обычные строки истории формы получают строковые ключи и защиту от изменений
сразу при сборке из колонок. Вложенные данные импорта проходят прежнюю
проверку. Общедоступное чтение по-прежнему возвращает редактируемые данные.

### Замер чтения

Godot 4.8, Linux без графики, 9 доступных логических процессоров. Сравнение
с `2aa991e` на одних и тех же файлах. Оба загрузчика работали в одном процессе,
по очереди в отдельном потоке с низким приоритетом. После прогрева каждой
версии порядок менялся в каждой из четырёх пар. В таблице приведены медианы
времени вызова `_prepare_primary_load` с запуском и завершением потока.
Контрольные суммы JSON восстановленных профилей с полной точностью совпали.
Нормализация карьеры, запуск мира и отрисовка не измерялись.

| 128 профилей | До, мс | После, мс | Сокращение времени |
| --- | ---: | ---: | ---: |
| 525 записей развития на игрока | 1 256 | 846 | 33% |
| 1 050 записей формы на игрока | 441 | 280 | 36% |
| Обе истории | 2 650 | 1 617 | 39% |
| Обе истории, повтор на итоговой версии | 1 965 | 1 222 | 38% |

За основу взята `_fixture(525)` из `tests/career_history_storage_test.gd`.
Для смешанной выборки добавлены по две записи формы в день. При нумерации
с нуля чётные записи соответствуют TRAIN, нечётные REST. Значения полей
`form`, `fatigue`, `strain` и `confidence` равны `55+sin(i)`, `i%90`, нулю
и `50+cos(i)`. В выборке только с формой удалена ветка `development`.

### Где растёт объём

В смешанной выборке файл занимает 1,27 МБ, распакованный поток NRZ3
30,18 МБ, развёрнутый JSON 58,87 МБ. Прирост статической памяти Godot при
удержании результата около 293,5 МБ в обеих версиях. Пик процесса не измерялся.
В распакованном потоке 19,70 МБ приходится на характеристики, 1,85 МБ на
карты и 7,62 МБ на форму. Состав реального слота можно проверить по разделам
в соседнем файле `career_N.json.size-report.json`.

Изолированные эксперименты, которые не включены в игровой загрузчик и писатель:

- При изменении одного навыка текущая колонка заново хранит весь набор.
  Список полей один раз и пары «индекс поля, новое значение» на каждое
  изменение навыков и карт сократили расчётный поток до 10,82 МБ (−64%).
  Все значения восстановлены для сверки. Экономия зависит от числа изменившихся
  полей. Потребуется версионирование формата и проверка восстановления.
- Последние 30 дней оставлены в словарях. Более старые числовые поля перенесены
  в `PackedFloat64Array`, действия в `PackedStringArray` с проверкой каждой строки
  после обратной сборки. В отдельном запуске прирост статической памяти
  уменьшился с 293,83 до 194,13 МБ после переноса формы и до 46,55 МБ после
  переноса обеих историй. Перенос выполнялся уже после загрузки. До применения
  в игре нужны проверки поздних исправлений, доступа к старым дням и снимков.
