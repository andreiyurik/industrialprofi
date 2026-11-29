---
summary: One profession, one header, five sticky tabs — Обзор (landing), Теория, Практика, Библиотека, Словарь — plus /projects and calculators.
paths:
  - "app/controllers/paths_controller.rb"
  - "app/controllers/paths/**"
  - "app/controllers/courses_controller.rb"
  - "app/controllers/lessons_controller.rb"
  - "app/controllers/projects_controller.rb"
  - "app/controllers/calculators_controller.rb"
  - "app/controllers/concerns/path_scoped.rb"
  - "app/models/path/landing.rb"
  - "app/models/path/maturity.rb"
  - "app/models/path/inventory.rb"
  - "app/models/path/contributors.rb"
  - "app/models/glossary_term.rb"
  - "app/models/resource_library.rb"
  - "app/models/calculator.rb"
  - "app/views/paths/**"
---

# Profession hub

```mermaid
flowchart TB
  Header["Header: emblem · maturity · title · sticky tabs"]
  Header --> Overview["Обзор /paths/:slug<br>pitch, CTA → scene → tiles → doors → route → credits"]
  Header --> Theory["Теория /theory<br>chapter cards, continue CTA"]
  Header --> Practice["Практика /practice<br>tasks on the difficulty ladder"]
  Header --> Glossary["Словарь /glossary<br>only where lessons define terms"]
  Header --> Library["Библиотека /library<br>documents + calculators"]
```

- **Header** (`paths/_hub_header`): the overview carries the pitch — emblem, the maturity
  line (the stage in words, not «1/4»; it opens the gauge), title, description, the start
  button. Every other tab gets one left-aligned row — emblem, title, maturity, and the
  start/continue button on the right — so its content starts on the first screen. The tab
  row is sticky and carries no numbers: each count lives once, in the overview's doors and
  on the chapter cards, both fed by `Path::Inventory`, the one place that counts chapters,
  lessons, tasks, documents, calculators and terms.
- **Chapter cards** (`paths/_course_card`, the theory tab): the whole card is the link (the
  title's box is stretched over it), numbered in the drawing's face; a progress ring
  replaces the plain disc only once the reader has started the chapter.
- **Overview order** (`paths/_landing`): scene → first paragraph of «О профессии» (the rest
  behind «Читать дальше») → highlights as tiles (`**Навык:** пояснение` splits into title and
  small print) → doors into the tabs → the chapter route → pros/cons → FAQ → history → the
  start button again → credits (curators, contributors, maturity). The doors and the route
  render for every profession; the slots only when filled.
- **Scene** (`paths/scenes/_<slug>`, `scene-<slug>.css`, shared `scene.css`): the animated
  drawing that opens the overview — an inline SVG telling one working situation on a
  10–12 s lap, a line that narrates its three phases, and six legend chips that open the
  chapters and light their part of the drawing on hover. Drawn by a developer, one partial
  and one stylesheet per profession; the shared pen (`art-*` classes) keeps them in one
  hand. Words live in `paths.scenes.<slug>`. A profession without a partial has no scene.
  Not editable in the admin on purpose: a form would cap every scene at one generic
  layout, and pasted markup would be stored script on a public page. The brief for
  drawing one is `tools/PROFESSION_SCENE.md`.
- **One scene, two places**: the partial takes `mode:` — `:full` on the overview (drawing,
  phases, legend) and `:poster` on the catalog card (a crop of the drawing frozen `--poster`
  seconds into its lap, running on hover). `uid:` keeps SVG ids apart when a scene is drawn
  twice on a page. A profession without a scene gets an emblem poster.
- **Home hero** (`paths/index`, `home.css`): a heading, one line, a button and a quiet
  link, the sheet, one status line. The heading is set in the drawing's GOST
  face and types itself once per browser session (`typed_heading` puts each letter in a
  span, CSS types them, the `typed` controller remembers the session). The line carries
  a red-pencil correction (`pencil_fix`: a `<del>` under an inline SVG stroke, then an
  `<ins>`; CSS draws it after the heading); the quiet link goes to `/contribute`
  ([decision](../decisions/2026-11-28-hero-names-the-contributor-door.md)). A «Профессии» heading and breathing room separate
  the sheet from the catalog cards.
- **Home sheet** (`paths/_blueprint`, `paths/blueprint/*`, `blueprint.css`): one drawing that
  belongs to no single profession — a power panel, a control cabinet and a pump on drawing
  paper. The parts are partials laid out twice: a portrait sheet for phones and a
  landscape one from 64em, where the pump is drawn 1.6× as the subject; CSS shows one.
  Professions hang on it as callouts (`PathsHelper::BLUEPRINT_SLOTS` maps a slug to its
  place; one without a place lives in the catalog only). The landscape sheet's title
  block credits the community, links its vacant «Н. контр.» cell to `/contribute` and
  its revision count (`LessonRevision.in_catalog`) to `/changes`, and states the price —
  below 64em, where there is no title block, a line under the sheet says it.
- **The sheet is a game** (`plant` Stimulus controller): the visitor presses the parts
  themselves — the supply, control and motor breakers, the valve, «Пуск». An orange
  marker arrow (`data-next`) points at the next part; the controller keeps the state as
  data attributes on the figure and `blueprint.css` draws each one. A start with the valve
  shut, or shutting it on the run, trips the dry-run protection; every refusal says why
  and links to the profession that explains it. The result line gives the time and the
  attempt, then «how it works», share (Web Share, else the clipboard) and «again», next
  to a lockout tag that reads «Править можно. Работают люди» and leads to `/contribute`.
  The tag is a damped pendulum (`placard` controller): it drops in, and a pointer pass,
  a drag or a page scroll sets it swinging; reduced motion leaves it a plain link.
  Without JS the sheet simply runs. Metrika goals: `plant_started`, `plant_launched`,
  `link_copied`.
- **Landing «О профессии»** (`Path::Landing`): six slots in one JSON column
  (`paths.landing`: about/history/faq markdown; highlights/pros/cons line lists) +
  `has_one_attached :cover` (also the og:image). Carried by packs as `landing.yml` +
  `cover.*`; frozen by an expert's edit, but an empty landing is filled even on a
  human-owned profession (`Path#fill_landing`). National specifics live in prose; a new
  slot becomes code only when two professions ask.
- **Hobby shelf**: `paths.field` is `industry` or `hobby` (`field:` in `path.yml`).
  Hobby maps render in `.catalog-hobby` between the grid and «В планах», never in the main grid or
  dashboard suggestions — see [the decision](../decisions/2026-09-27-hobby-shelf.md).
  Outside the import digest, so adding it froze nothing.
- **Unlisted**: `Path.in_catalog` (published and `listed`) feeds the catalog, dashboard
  suggestions, practice, library, glossary, changes feed and calculator index; an unlisted
  hub and its lessons stay public with a notice. The journal form keeps every profession so
  existing entries stay editable. `listed:` in `path.yml` applies only on create — after that
  the admin checkbox owns it. See
  [the decision](../decisions/2026-11-01-focus-two-professions.md).
- **Glossary**: `GlossaryTerm` rows are owned by the lesson that explains each term,
  edited next to its links, `terms:` in pack frontmatter.
- `Path::Progress` is the per-reader null object the hub reads — no `Current.user`
  branching in views.
- The old `?path=` views of `/projects`, `/resources`, `/glossary` 301 into the hub; the
  site-wide pages stay in the footer and palette. Every tab ends in «Улучшить карту».
- **Projects** (`/projects`): all `kind: practice` lessons across published paths with
  difficulty filters.
- **Calculators** (`/calculators`): a code registry (no DB) + one Stimulus controller for
  all the math; calculators that draw add a scene controller
  (`controllers/calculators/*_controller.js`) over `diagrams/_<slug>.html.erb` and a `viz-<slug>.css`.
- **Resources** carry `country_code` (nil = universal) — one lesson, different documents
  per country.
