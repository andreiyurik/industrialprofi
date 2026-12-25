---
summary: A one-scenario troubleshooting pilot («Вызов на объект»), the single exception to the mechanics pause; kept only if engineers finish it and ask for more.
date: 2026-12-24
status: superseded
revisit_when: 5–10 engineers have been asked to play the pilot scenario
paths:
  - "app/models/incident.rb"
  - "app/models/incident/**"
  - "app/controllers/incidents_controller.rb"
  - "app/views/incidents/**"
  - "config/locales/incidents/**"
---

# Incidents pilot

Superseded by [callouts as chapter practice](2026-12-25-callouts-as-chapter-practice.md).

A pilot, not a released feature: one scenario on the training pump station, where the
reader finds a fault by choosing checks that cost time. It is one exception to the pause
in [users before features](2026-09-21-users-before-features.md), not the end of it.

- **Scope:** `Incident` registry in code, the whole run lives in the URL (`steps[]`). No
  tables, accounts, saved results, scores or real-time timer. The page is `noindex` and
  absent from `/roadmap`.
- **Continue** only if 5–10 engineers play it to the end and ask for more.
- **Otherwise delete it:** the route, model, controller, views, locales, stylesheet,
  `announcer` controller and the lesson partial.
- Named `Incident` because "callout" already means the lesson blockquotes.
