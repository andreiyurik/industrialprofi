# Схема в статье

Схема объясняет одну мысль статьи движением: что течёт, переключается или меняется во
времени. Это код в репозитории (inline SVG + CSS), не загрузка: запрет на SVG-вложения
сохраняется. В статье: `![<что на схеме>](diagram:<slug>)` и строка `*подпись*`.

## Файлы одной схемы

Слаг добавляется в `Diagram::SLUGS`, строка `@use` — в `application.scss`.

- `app/views/diagrams/_<slug_с_подчёркиваниями>.html.erb`
- `app/assets/stylesheets/diagram-<slug>.css`
- `config/locales/diagrams/<slug>.ru.yml` и `.en.yml` (ключи `diagrams.<slug_с_подчёркиваниями>`)

## Каркас

Схема с переключателями (radio) объявляет `uid` и строит на нём `name`/`id`. Схема без переключателей пишет `locals: (caption: nil)` и добавляет slug в `Diagram::STATIC` — иначе страница урока падает или линтер ругается на неиспользуемый `uid`.

```erb
<%# locals: (caption: nil, uid: "d") -%>
<%= render layout: "diagrams/figure", locals: { slug: "<slug>", caption: caption } do %>
  <div class="diagram__stage">
    <svg class="diagram__art" viewBox="0 0 480 300" role="img" aria-label="…">…</svg>
  </div>
  <p class="diagram__phases">…</p>
<% end %>
```

## Правила этого вида

Общее ремесло — в [SKILL.md](../SKILL.md).

- Перо общее (`scene.css`): `art-ink`, `art-quiet`, `art-far`, `art-body`, `art-wire`,
  `art-dots`, `art-tag`. Цвет только из токенов: синий — то, что течёт, красный — авария,
  янтарный и зелёный — состояние. Без картинок и JavaScript.
- Все ключевые кадры на одной шкале (`--lap`), сдвиги — через `--delay`: по нему
  проверка останавливает кадр.
- Если читателю полезно переключать самому — radio в `.diagram__controls` с классом
  `.diagram__option` и `:has()` в CSS; `id` и `name` начинаются со слага.
- Все `id`, классы и `@keyframes` начинаются с приставки схемы.
- `scene.css` собирается после файлов схем: пишите селекторы от `.diagram.diagram-<slug>`.
- При `prefers-reduced-motion` у схемы с переключателями виден итог каждого варианта.

## Проверка кадрами

```
bin/rails runner tools/diagram_shots.rb <slug> <папка> 0,2,4,6,8 dark 720
bin/rails runner tools/diagram_shots.rb <slug> <папка> 4 light 360
```

Этот скрипт рисует схему без сервера; шестой аргумент — `id` radio, которые нужно
включить. На готовой странице урока прогони `check_scene.rb` из SKILL.md. Перед
публикацией схему смотрит практик профессии.
