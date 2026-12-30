# Геометрия персонажа квартиры

В файлах `left.res`, `right.res`, `suit.res` и `portrait.glb` используется геометрия MakeHuman HM08. Авторы исходных материалов — MakeHuman Team, Manuel Bastioni, Data Collection AB, Joel Palmius и Jonas Hauquier. Материалы выпущены под [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). [Условия для ассетов](https://github.com/makehumancommunity/makehuman/blob/a8bc2d54ff0ac92e78ff71431b1023eda42bf482/LICENSE.md). Код MakeHuman в игру не включён.

## Использованные данные

- [Сетка и основа одежды](https://github.com/makehumancommunity/makehuman/blob/a8bc2d54ff0ac92e78ff71431b1023eda42bf482/makehuman/data/3dobjs/base.obj)
- [Форма тела взрослого персонажа](https://github.com/makehumancommunity/makehuman/blob/a8bc2d54ff0ac92e78ff71431b1023eda42bf482/makehuman/data/targets/macrodetails/caucasian-male-young.target)
- [Суставы](https://github.com/makehumancommunity/makehuman/blob/a8bc2d54ff0ac92e78ff71431b1023eda42bf482/makehuman/data/rigs/default.mhskel)
- [Веса вершин](https://github.com/makehumancommunity/makehuman/blob/a8bc2d54ff0ac92e78ff71431b1023eda42bf482/makehuman/data/rigs/default_weights.mhw)

## Адаптация

Кисти выделены из сетки тела, пальцы развёрнуты в исходную позу игрового скелета. Размеры фаланг соответствуют разметке клавиш и мыши. У каждой кисти 15 костей пальцев, запястье и предплечье. На кухне используются те же сетки с отдельными позами для ручки холодильника и напитков.

Для лица адаптирована сетка головы HM08. Веки закрываются морфом Blink. Радужка и белок вращаются вокруг общего центра глаза. Брови повторяют рельеф надбровных дуг. Сетка Neck имеет высоту 10 см в исходной позе и подстраивается под наклон головы. Волосы и гарнитура взяты из прежней модели. Узел Headset движется независимо от головы.

Одежда построена на группе helper-tights. После сглаживания добавлены припуски, складки, цветовые зоны и координаты ткани. Веса сведены к четырём влияниям на вершину. Порядок костей в clothing.gd соответствует ресурсу suit.res. Спина имеет индекс 0, левая сторона занимает индексы 1–5, правая — 6–10. Каждая сторона включает бедро, голень, стопу, плечо и предплечье.

Проверки поз, длины конечностей, пальцев, опоры головы и перехода к подъёму находятся в tests/apartment_arm_test.gd. Для визуальной проверки используется apartment_preview/main.tscn. Слой 18 содержит голову для отражений, слой 19 — тело и кисти.
