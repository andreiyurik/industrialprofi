# Docs index

The project wiki: one page per subject, one line per page here. Read this first, then
open only what the task needs. How the wiki is kept is in
[conventions/docs.md](conventions/docs.md). Content-authoring docs are in Russian under
`tools/` (start at `tools/CONTENT_FACTORY.md`).

## Product

- [VISION](VISION.md) — what we build, for whom and why; business model, roadmap, the not-building list.
- [PROFESSION_BACKLOG](PROFESSION_BACKLOG.md) — which professions to package next and why.
- [SOURCING](SOURCING.md) — where each trade's world-best practice comes from.
- [COMMUNITY](COMMUNITY.md) — how content grows through other people: funnel, doors in the app, work outside it.

## Architecture

- [ARCHITECTURE](ARCHITECTURE.md) — the running system on one page; links to every subsystem.
- [Profession hub](architecture/profession-hub.md) — landing, theory, practice, glossary, library tabs.
- [Learning loop](architecture/learning-loop.md) — completion, dashboard, journal, retention email.
- [Editing pipeline](architecture/editing-pipeline.md) — suggestions → review → immutable revisions.
- [Accounts and roles](architecture/accounts-and-roles.md) — signup, trust ladder, grants, profiles.
- [Personal maps](architecture/personal-maps.md) — overlays on a profession, never copies.
- [Search and palette](architecture/search-and-palette.md) — FTS5 search and Ctrl+K.
- [Admin and operations](architecture/admin-and-operations.md) — dashboard, action log, feedback, monitoring.

## Conventions

Loaded automatically by Claude Code when it touches the matching files (`.claude/rules/`).

- [rails](conventions/rails.md) — controllers, models, jobs, tests.
- [views](conventions/views.md) — ERB, Turbo, i18n, emblems, account menu.
- [css](conventions/css.md) — stylesheet layout, OKLCH tokens, fonts, spacing, icons.
- [javascript](conventions/javascript.md) — Stimulus shape, helpers, native Web APIs.
- [content-model](conventions/content-model.md) — hierarchy, invariants, importer.
- [lessons](conventions/lessons.md) — the lesson and practice-task format.
- [docs](conventions/docs.md) — how this wiki is written, linted and opened in Obsidian.

## Decisions

Settled — don't re-propose without the listed trigger.

- [2026-06-12 Narrow wedge, wide ceiling](decisions/2026-06-12-narrow-wedge-wide-ceiling.md) — claims stay narrow, the author board spans wide.
- [2026-06-22 No continuity runbook](decisions/2026-06-22-no-continuity-doc.md) — bus-factor mitigation lives out-of-band.
- [2026-06-24 No realtime chat](decisions/2026-06-24-no-realtime-chat.md) — async feedback with an honest SLA.
- [2026-06-24 No leaderboard](decisions/2026-06-24-no-leaderboard.md) — attribution, not competition.
- [2026-06-24 No uploads on private models](decisions/2026-06-24-no-uploads-on-private-models.md) — the SQLite disk is the app's life.
- [2026-06-24 Monetization deferred](decisions/2026-06-24-monetization-deferred.md) — free forever, retention before revenue.
- [2026-06-24 No wiki social governance](decisions/2026-06-24-no-wiki-social-governance.md) — wiki data mechanics only.
- [2026-06-27 Callouts are blockquotes](decisions/2026-06-27-callouts-are-blockquotes.md) — no custom editor block.
- [2026-06-27 Lesson images: editor-gated](decisions/2026-06-27-lesson-images-editor-gated.md) — no SVG, no watermark, local blobs; web-filled placeholders too.
- [2026-07-11 Lessons have no draft status](decisions/2026-07-11-lessons-have-no-draft-status.md) — transparency over a gate.
- [2026-07-15 SQLite backups, not Litestream](decisions/2026-07-15-sqlite-backups-not-litestream.md) — `.backup` + cron + rclone.
- [2026-07-16 No notification bell](decisions/2026-07-16-no-notification-bell.md) — the one loop is already closed.
- [2026-07-16 Unwritten profession is copy](decisions/2026-07-16-unwritten-profession-is-copy.md) — never an empty Path.
- [2026-07-31 No community maps shelf](decisions/2026-07-31-no-community-maps-shelf.md) — sandbox + promotion instead.
- [2026-07-31 Spacing primitives: three sizes](decisions/2026-07-31-spacing-primitives-three-sizes.md) — no fourth tier.
- [2026-08-04 Symmetric URL locales](decisions/2026-08-04-symmetric-url-locales.md) — `/ru` and `/en`, content in one locale.
- [2026-09-21 Users before features](decisions/2026-09-21-users-before-features.md) — measure real learners on one profession before building more.
- [2026-09-27 Hobby shelf](decisions/2026-09-27-hobby-shelf.md) — `paths.field`, a quiet section below the catalog, same curated pipeline.
- [2026-10-02 Node for dev tools only](decisions/2026-10-02-node-for-dev-tools-only.md) — Herb's linter in CI; nothing Node ships to production.
- [2026-10-13 Community doors](decisions/2026-10-13-community-doors.md) — every gap public, one link is a contribution; no new roles, models or uploads.
- [2026-11-01 Focus on two professions](decisions/2026-11-01-focus-two-professions.md) — superseded 2026-12-22. АСУ ТП and Электрик listed; the rest unlisted but reachable; calculators in the header.
- [2026-11-24 Light and dark themes](decisions/2026-11-24-light-and-dark-themes.md) — warm paper and graphite from one token set; OS default, footer switch.
- [2026-11-28 The hero names the contributor door](decisions/2026-11-28-hero-names-the-contributor-door.md) — the first screen says the maps are open and correctable; work queues stay below.
- [2026-11-28 Lesson diagrams are code](decisions/2026-11-28-lesson-diagrams-are-code.md) — animated schemes ship by pull request.
- [2026-11-30 Interactive figures are prebuilt pages](decisions/2026-11-30-interactive-figures-are-prebuilt-pages.md) — isometric device figures are static pages in a frame, used sparingly.
- [2026-12-22 Many professions listed](decisions/2026-12-22-many-professions-listed.md) — the two-profession limit is lifted; calculators in the header stay.
- [2026-12-24 Incidents pilot](decisions/2026-12-24-incidents-pilot.md) — superseded 2026-12-25. One troubleshooting scenario as a trial.
- [2026-12-25 Callouts as chapter practice](decisions/2026-12-25-callouts-as-chapter-practice.md) — theory lessons lose their tasks everywhere; practice is separate lessons plus callouts.
- [2026-12-25 Callouts in every trade](decisions/2026-12-25-callouts-in-every-trade.md) — one callout per profession by one set of principles; storage and repeats wait for real players.
- [2026-12-28 Two robotics maps](decisions/2026-12-28-two-robotics-maps.md) — humanoids and open source first; industrial robots are a separate later profession.

## Operations

- [DEPLOY](DEPLOY.md) — first-deploy runbook, backups, monitoring.
