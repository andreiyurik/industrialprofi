---
summary: Interactive isometric figures are prebuilt static pages in `public/figures`, framed through `diagram:<slug>`; their JavaScript stays inside the frame.
date: 2026-11-30
status: accepted
revisit_when: a figure needs the site's tokens or translations at render time, or figures outgrow a handful per profession
---

# Interactive figures are prebuilt pages

Where the lesson is about how a device works inside, it may carry an interactive isometric
figure: a page drawn with the [Anatomy](https://github.com/wheresryan22/anatomy) kit, built
by `tools/figures/<slug>.mjs` into `public/figures/<slug>.<locale>.html` and framed by
`Diagram` like any other scheme. Point use only: a handful per profession, each checked by a
practitioner.

This amends [lesson diagrams are code](2026-11-28-lesson-diagrams-are-code.md): schemes stay
inline SVG + CSS without JavaScript; script is allowed only inside these reviewed pages.

**Why.** A frame keeps a few hundred kilobytes of generated drawing, its script and its
palette out of the lesson HTML, the stylesheet and the importmap, and costs nothing at
runtime: Node runs only when a figure is rebuilt. The price is that a figure's labels are
baked in per language and its greys are the kit's own, not the OKLCH tokens; only the
light or dark theme is passed in.

Related: [authoring prompt](../../tools/skills/svg-scene/references/device-figure.md).
