---
summary: In one АСУ ТП section practice moves out of the lessons into callouts («Вызов») and hands-on tasks; other sections wait for the result.
date: 2026-12-25
status: accepted
revisit_when: five people have played the three sensor callouts
paths:
  - "app/models/incident.rb"
  - "app/models/incident/**"
  - "app/views/incidents/**"
  - "config/locales/incidents/**"
---

# Callouts as chapter practice

A reader does not stop mid-theory to weld a joint or open CODESYS, so tasks at the end of
lessons get skipped. The trial is one section, «Полевой уровень: КИПиА».

- **Lesson:** text, self-check questions with folded answers, sources. No task.
- **Callouts** close the section and fade the help: «Смотри» (follow a technician),
  «Вместе» (predict each reading), «Сам» (no hints). All use the training pump station.
- **The diagram is the playing field:** the learner presses equipment on an SVG station;
  readings appear on it, the fault only at the end. Text stays a caption. No JS of our own.
- **Hands-on** tasks stay as practice lessons beside the callouts on «Практика».
- No points, ranks, streaks or real-time timer. The run still lives in the URL; no tables.
- **Continue** to other sections only if people ask for the next callout.

This is an exception to the mechanics pause in
[users before features](2026-09-21-users-before-features.md).
