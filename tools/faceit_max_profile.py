"""Анализ уже записанных логов tests/max_world_probe.tscn с NR_PROFILE_MAX=1.

python tools/faceit_max_profile.py before.log
python tools/faceit_max_profile.py before1.log before2.log --after after1.log after2.log

Один полный запуск на файл. Скрипт только читает логи. Godot не запускается.
"""
import argparse
import json
import re
from pathlib import Path
from statistics import median

LABELS = {
    "queue": "Обновление очереди",
    "ensure": "Подбор и прочее внутри ensure",
    "join": "Ожидание ранних задач и проверка",
    "rounds": "Этап раундов без записи результатов",
    "settle": "Запись результатов",
    "other": "Остаток внутри FACEIT",
    "faceit": "FACEIT всего",
    "prepare": "Ранняя подготовка вне FACEIT",
    "combined": "FACEIT с ранней подготовкой",
    "world": "Весь интервал WORLD_END",
}
DETAILS = {
    "queue_arrivals_us": "Опрос с новыми заявками",
    "queue_scan_us": "  Обход состава",
    "queue_cleanup_us": "Опрос без новых заявок",
    "queue_recheck_us": "  Проверка действующих записей",
    "mm_busy_us": "Занятые аккаунты и владельцы LIVE",
    "mm_profiles_us": "Разбор кандидатов",
    "mm_anchors_us": "Начальный порядок поиска",
    "mm_index_us": "Построение индекса ELO",
    "mm_attempt_us": "Попытки подбора",
    "mm_offer_us": "Публикация новых NPC-комнат",
    "wait_early_us": "Ожидание ранних задач",
    "wait_work_us": "  До завершения последней задачи",
    "wait_delivery_us": "  После завершения последней задачи",
    "cpu_restore_us": "Подготовка оставшихся групп",
    "cpu_play_us": "Расчёт оставшихся групп",
    "settle_archive_us": "Проверка и архив",
    "settle_players_us": "Запись прогресса",
    "settle_entry_us": "  Подготовка строк истории",
    "settle_stats_us": "  Статистика аккаунта и карты",
    "settle_services_us": "  Архив Elo, компенсации и контракты",
    "settle_ladder_us": "  План занятий и месячный рейтинг",
    "settle_activity_us": "  Занятость и опыт ролей",
    "settle_growth_us": "  Пакетное развитие навыков",
    "settle_form_us": "  Форма и партии после карты",
    "settle_followers_us": "Подписчики",
    "settle_social_us": "Социальные связи и модерация",
}


def fields(line):
    return {k: int(v) for k, v in re.findall(r"(\w+)=\s*(-?\d+)", line)}


def read(path):
    data = path.read_bytes()
    encoding = "utf-16" if data.startswith((b"\xff\xfe", b"\xfe\xff")) else "utf-8-sig"
    lines = data.decode(encoding).splitlines()
    if any("SCRIPT ERROR:" in line or "ERROR:" in line for line in lines):
        raise ValueError(f"{path} — в логе есть ошибки Godot")
    if any("WORLD_AUDIT " in line for line in lines):
        raise ValueError(f"{path} — прогон с проверкой всех комнат нельзя включать в замер времени")
    digests = [line.partition("WORLD_DIGEST ")[2].strip() for line in lines if "WORLD_DIGEST " in line]
    if len(digests) > 1 or (digests and not re.fullmatch(r"career=[0-9a-f]{64} engines=[0-9a-f]{64}", digests[0])):
        raise ValueError(f"{path} — некорректный WORLD_DIGEST")

    def marker(name):
        hits = [line.partition(name)[2] for line in lines if name in line]
        if len(hits) != 1:
            raise ValueError(f"{path} — требуется одна строка {name}, найдено {len(hits)}")
        return fields(hits[0])

    start = marker("WORLD_BEGIN ")
    end = marker("WORLD_END ")
    check = marker("WORLD_CHECK ")
    marker("WORLD_PASS")
    steps = [json.JSONDecoder().raw_decode(line.partition("MAX_PROFILE ")[2].lstrip())[0]
             for line in lines if "MAX_PROFILE " in line]
    stamp = start["start"]
    trace = []
    for row in steps:
        if row["start_stamp"] != stamp or row["minutes"] <= 0 or row["stamp"] != stamp + row["minutes"]:
            raise ValueError(f"{path} — нарушен порядок шагов после {stamp}")
        stamp = row["stamp"]
        trace.append(tuple(row[k] for k in ("stamp", "rounds", "aim_duels", "population", "newcomers", "queue_polls", "room_rounds")))
    if not steps or stamp != start["start"] + end["minutes"]:
        raise ValueError(f"{path} — неполный MAX_PROFILE. Нужен NR_PROFILE_MAX=1")
    for k in ("players", "aim", "live", "queue", "life", "dm"):
        if k not in check:
            raise ValueError(f"{path} — пропущено поле WORLD_CHECK {k}")

    def total(k):
        return sum(row.get(k, 0) for row in steps)
    if total("rounds") != end["rounds"] or total("queue_polls") == 0:
        raise ValueError(f"{path} — проверьте число раундов и наличие замеров очереди")
    f = sum(row["faceit_us"] for row in steps)
    ensure, queue = total("ensure_us"), total("queue_us")
    rounds, settle = total("rounds_us"), total("settle_us")
    join = total("join_validate_us")
    times = dict(queue=queue, ensure=ensure-queue, join=join, rounds=rounds-settle,
                 settle=settle, other=f-ensure-join-rounds, faceit=f,
                 prepare=total("live_prepare_us"), combined=f+total("live_prepare_us"), world=end["us"])
    if min(times.values()) < 0 or f == 0 or end["us"] <= 0:
        raise ValueError(f"{path} — проверьте вложенность и версии таймеров")
    native = any("NATIVE CORE READY" in line for line in lines)
    if any("queue_arrivals_us" in r or "queue_cleanup_us" in r for r in steps):
        times.update({k: total(k) for k in DETAILS if any(k in r for r in steps)})
    if "wait_early_us" in times and "wait_delivery_us" in times:
        if times["wait_delivery_us"] > times["wait_early_us"]:
            raise ValueError(f"{path} — неверное время ожидания LIVE")
        times["wait_work_us"] = times["wait_early_us"] - times["wait_delivery_us"]
    signature = (start, {k: end[k] for k in ("minutes", "maps", "rounds", "active", "queue")},
                 check, trace, native, digests)
    print(f"{path} — шагов {len(steps)}, карт {end['maps']}, зачтённых раундов {end['rounds']}, "
          f"опросов очереди {total('queue_polls')}, ранних расчётов {total('early_rooms')}/{total('room_rounds')}")
    if any("settle_stats_batches" in row for row in steps):
        print(f"  Карт с пакетной статистикой {total('settle_stats_batches')}, "
              f"с прямым расчётом развития {total('settle_direct')}")
    return times, signature


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("before", nargs="+", type=Path)
    parser.add_argument("--after", nargs="+", type=Path)
    args = parser.parse_args()
    groups = []
    baseline = None
    try:
        for paths in (args.before, args.after):
            if not paths:
                continue
            samples = []
            for path in paths:
                times, signature = read(path)
                if baseline is None:
                    baseline = signature
                for label, a, b in zip(("старт", "итоговые счётчики", "WORLD_CHECK", "шаги", "нативный режим", "WORLD_DIGEST"), baseline, signature):
                    if a != b:
                        raise ValueError(f"{path} — отличаются {label}. Сравнение остановлено")
                samples.append(times)
            groups.append({k: median(s[k] for s in samples) / 1000
                           for k in (*LABELS, *DETAILS) if all(k in sample for sample in samples)})
    except (OSError, ValueError, KeyError, TypeError) as exc:
        parser.error(str(exc))
    print("\nМедианы в мс. Слева исходные замеры, справа новые, если указаны.")
    for key, label in LABELS.items():
        print(f"{label:40}", *(f"{group[key]:10.2f}" for group in groups))
    if any("queue_arrivals_us" in group for group in groups):
        print("\nВложенные операции в мс. Прочерк означает отсутствие детализации.")
        for key, label in DETAILS.items():
            print(f"{label:40}", *(f"{group[key]:10.2f}" if key in group else f"{'—':>10}" for group in groups))
    print(f"Бюджет FACEIT для ×3 равен {groups[0]['faceit']/3:.2f} мс.")
    if len(groups) == 2:
        print(f"Ускорение FACEIT ×{groups[0]['faceit']/groups[1]['faceit']:.3f}, "
              f"с ранней подготовкой ×{groups[0]['combined']/groups[1]['combined']:.3f}, "
              f"всего интервала ×{groups[0]['world']/groups[1]['world']:.3f}.")
    print("Таймеры включают ожидание. Медианы отдельных этапов могут не складываться в общий итог.")
    if baseline[-1]:
        print("Логи содержат SHA-256 карьеры, результатов и RNG оставшихся в памяти движков.")
    else:
        print("WORLD_CHECK охватывает часть состояния. Для проверки SHA-256 добавьте --digest.")


if __name__ == "__main__":
    main()
