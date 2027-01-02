# Арены CYBERSHOKE

Модели Mirage и Dust II для ESPORTS CAREER SIMULATOR собраны в Blender по предоставленным планам. Материалы упакованы в GLB. Для импорта достаточно открыть проект в Godot 4.8. Игровая сцена загружает модель выбранного сервера. Симуляция и мини-карта используют компактные данные из одноимённого файла .tres.

## Обновление геометрии

1. Сохраните масштаб в метрах и префиксы групп поверхностей в названиях объектов. Замените соответствующий GLB. Из корня репозитория запустите `blender -b --factory-startup -P tools/dm/bake.py`. Промежуточные массивы попадут в .godot.
2. Проверьте ориентиры, высоты, направления спрыгиваний и очередность открытия проходов в tools/dm/paths.py. Первые девять точек каждой карты задают районы. Для пересчёта маршрутов выполните `python tools/dm/routes.py` с установленным NumPy.
3. После импорта проверьте обе сцены командой `godot --headless --audio-driver Dummy --path . --script res://tests/dm_arena_navigation_test.gd` в изолированном тестовом профиле. Тест сверяет контрольные суммы моделей, двустороннюю проходимость, односторонние спуски, видимость между этажами, загрузку материалов, радар и перемещения при изменении состава. Повторы и расчёт боёв проверяет tests/cybershoke_contact_latency_test.gd.

Сетка с шагом 20 см хранит до двух уровней пола в ячейке. Ступени проверяются по высоте каждого шага. Направленные спуски с лесов A и из апартаментов B доступны только при свободном приземлении. Новые игроки появляются на открытых участках маршрутов. При уменьшении состава оставшиеся бойцы возвращаются пешком по доступным проходам.

## Материалы Mirage

- [Blue Plaster Weathered](https://polyhaven.com/a/blue_plaster_weathered)
- [Pavement 01](https://polyhaven.com/a/pavement_01)
- [Plastered Wall](https://polyhaven.com/a/plastered_wall)
- [Rough Plaster Brick 02](https://polyhaven.com/a/rough_plaster_brick_02)
- [Weathered Brown Planks](https://polyhaven.com/a/weathered_brown_planks)
- [White Sandstone Blocks 02](https://polyhaven.com/a/white_sandstone_blocks_02)
- [White Sandstone Bricks](https://polyhaven.com/a/white_sandstone_bricks)
- [Worn Concrete Floor](https://polyhaven.com/a/worn_concrete_floor)

[Лицензия Poly Haven CC0](https://polyhaven.com/license)
