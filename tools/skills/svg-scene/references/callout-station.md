# Станция в вызове

Человек ищет неисправность, нажимая на оборудование. Образец — вызов `ekran-vret`.

## Файлы

- `app/models/incident.rb` — вызов: `scene(level:, fault:, pumping:, alarm:, rain:, live:)`
  и `place:` у каждой проверки (`controller`, `terminals`, `sensor`, `box`).
- `app/views/incidents/_station.html.erb` — двор и показания, `_cabinet.html.erb` — шкаф.
- `app/views/incidents/_<drawing>.html.erb` и `incidents-<drawing>.css` — своя сцена
  профессии: `scene(drawing: "car")`. Образцы — `_pumps`, `_car`, `_switchboard`.
- `app/views/incidents/_board.html.erb` — кнопки поверх схемы, вопрос, результат.
- `app/assets/stylesheets/incidents.css` — классы `st-*` и `station__*`.
- `config/locales/incidents/<slug>.{ru,en}.yml` — `goal`, `scene.*`, у проверок `tag`.

## Как устроено

- Кнопка — обычный HTML поверх SVG, место в процентах от viewBox. Сдвинул предмет —
  пересчитай `--x --y --w --h`.
- `tag` — короткое показание на схеме, `tag_<место>` — если оно видно в другом месте.
  `replaces:` убирает показания, которые после проверки больше не верны.
- Показание рисуй по `investigation.read?("ключ")`, а не `checked?`: проверка может ещё ждать
  прогноза, и рисунок выдаст ответ.
- На старте рисунок не врёт: то, что человек увидел бы сам, но рано, закрыто крышкой или коробом.
- В новых сценах причина появляется, когда вызов раскрыт (`solved?`). До этого и после провала
  её нет ни на рисунке, ни в HTML сцены, ни в `alt`.
- Новый сюжет на той же станции меняет `scene(...)`. Другой объект (сварочный пост, щит)
  получает свой шаблон с тем же приёмом: рисунок, кнопки поверх, результат рядом.
- Обозначения станции — в уроке `uchebnaya-nasosnaya-stanciya`.

## Тесты

```
bin/rails test test/models/incident_test.rb test/controllers/incidents_controller_test.rb test/locales_parity_test.rb
bin/rails test test/system/incidents_test.rb
```
