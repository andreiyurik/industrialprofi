---
summary: Stylesheet layout, OKLCH colour tokens, fonts, naming, spacing and icons — the Writebook canon.
paths:
  - "app/assets/stylesheets/**"
  - "app/assets/images/icons/**"
  - "app/assets/fonts/**"
---

# CSS conventions

Plain CSS, Writebook's file layout 1-to-1 (`_reset.css`, `base.css`, `colors.css`,
`layout.css`, `utilities.css`, `buttons.css`, `inputs.css`, `panels.css`…) plus
domain files. Reference: `tmp/references/writebook/app/assets/stylesheets/`.

## Build and cascade

- `application.scss` is an alphabetical list of `@use` lines; dartsass only
  concatenates and minifies it into `app/assets/builds/application.css`.
- **A new stylesheet must be added to that list** — otherwise it silently never
  ships; `test/assets/stylesheet_manifest_test.rb` catches it.
- No CSS layers: load order (filename-alphabetical, bedrock prefixed `_`) is the
  cascade. Gem stylesheets (lexxy, trix) stay separate links.
- Never write Sass (`$vars`, mixins, `@extend`), `@apply`, `@theme`, `@layer`, or
  `@import` between files. No `dark:`/`sm:` prefixes — use `@media` in the file.

## Colour

- OKLCH primitives in `:root` of `colors.css` (`--lch-*`); semantic tokens reference
  them via `oklch(var(--lch-*))` (`--color-bg`, `--color-ink`, `--color-link`,
  `--color-positive`/`-negative`…). **No raw hex/rgb/hsl anywhere.**
- A new colour is added as a primitive first, with a value in both themes. Historical
  names: `--lch-black` is the ink and `--lch-white` the page in either theme.
- Two themes: dark graphite in `:root`, warm paper in `:root[data-theme="light"]`,
  which overrides primitives only. `shared/_theme` always sets `data-theme`
  (auto follows the OS); the footer switch stores the choice in `localStorage`.
  Body text ≥7:1, muted ≥4.5:1, control borders ≥3:1 in both themes.
- A component never assumes dark: glows use `--color-glow`, «важно» uses
  `--color-signal` (and the home sheet's «start here» marker and caret, the one other
  use); `--lch-always-*` only for shadows and scrims.
- Surfaces separate by fill and ring, not a drawn border: a lifted card is
  `--color-surface` + `--shadow-surface` (`--shadow-surface-hover` on hover); a receding
  block is `--color-subtle-light` with no edge. `--color-ring` is the hairline inside them.
- `--color-action` (+ `--color-action-ink`) is the one filled-button blue; keep it to one
  filled button per view. `mark` / `.marker` is the hard-edged highlight — spend it on
  people's names and words, not on headings.
- Links are underlined at rest; hover changes the underline colour, never adds it.
- Monochrome + blue `--color-link` is the default. Colour is allowed where it helps
  scan or signal state (resource-type badges: norm=red, book=teal, video=purple,
  article=yellow, tool=green in `badges.css`) — reuse `.badge--*`, never a one-off hue.

## Type

- Self-hosted only (`app/assets/fonts/`, `@font-face` in `_fonts.css`); no CDN.
- One family, Golos Text (400/600/700/800, latin + cyrillic subsets): `--font-sans` for
  body/UI and `--font-display`, its alias for headings, declared in `base.css`. Largest
  titles: `font-weight: 800` + uppercase.
- Two scoped exceptions, not precedents: GOST type B for normative table/diagram
  labels; IBM Plex Mono for the lesson table-of-contents rail.

## Naming and components

- Hyphenated-flat (`.btn`, `.panel`), `--modifier` variants, `__element` only for a
  nested DOM piece.
- Component-local variables with defaults (`--btn-background`), overridden by modifiers.
- `.panel` (card), `.btn` (outlined; `--reversed` filled blue primary, `--negative`/
  `--positive`, `--small`/`--large`), `.input` (`--mono`/`--textarea`), `.badge`.
  Hover/focus is centralized in `base.css`.
- Containers: `.container` (72rem), `.container--reading` (56rem); `.section` /
  `.section--divided`. Body is a grid of named areas (header, main, banner, footer); the footer row takes the slack.

## Spacing

Use `--inline-space` / `--block-space` (+ `-half` / `-double`) from `utilities.css`,
not raw rem/px. Three sizes only — near-miss literals (container gutters, the
`0.75rem` cluster) stay literal on purpose; don't add a fourth tier for a repeat.

## Motion (Fizzy idiom)

- Named keyframes live in `animation.css`; a drawing's own choreography stays with it —
  `scene-<slug>.css` on one shared lap, `blueprint.css` for the home sheet. Top-layer enter/exit uses
  `@starting-style` + `transition-behavior: allow-discrete`.
- Explicit `transition-property` lists (never `all`), `ease-out`, ~100–300ms.
- Busy state: `form[aria-busy]` hides button children and overlays a masked
  `::after` spinner (`buttons.css`).
- Don't borrow once-campfire's CSS: its light+dark `filter: invert()` fights OKLCH.

## Icons

- One family: Phosphor, self-hosted in `app/assets/images/icons/`, one line each in
  `icons.css`, rendered by `icon_tag "name"` as a `mask-image` painted with
  `currentColor` (no SVG in HTML).
- Size from `--icon-size` on the context (default `1em`).
- Weight is in the name: `-light` for emblems ≥32px, regular below, `-fill` only
  as state (done/active/saved). Never bold, thin or duotone; never another set or PNG.
- `test/helpers/icon_tag_test.rb` fails on a typo, orphan or missing file.

## Verify

CSS can't break server rendering — check it visually in the browser, not with tests.
