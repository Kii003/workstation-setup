---
updated: 2026-11-28
sources: [[05-practices/llm-wiki-pattern]], Claude Code docs (memory, CLAUDE.md imports), mattpocock/skills (domain-modeling ADR-FORMAT, writing-for-agents)
tags: [project-structure, template, llm-wiki]
---

# Project standard: a mini wiki around the code

Every project is a **small Karpathy wiki around the code**. The code is the source of truth and is not wiki-fied; the knowledge around it is. Template: `_templates/project/` (created by `new-project`).

## Shape
```
<project>/
├── CLAUDE.md          SCHEMA + INDEX - < 200 lines: what, stack, hard limits, pitfalls,
│                      doc pointers WITH their trigger ("before X → read Y"); @-import only where-we-are
├── README.md          what / status / how to start / where secrets come from
├── inputs/            RAW - read-only (mails, specs, exports handed over)
├── docs/
│   ├── where-we-are.md   COMPILED current state - ONE page, overwritten at every session end
│   ├── adr/NNNN-slug.md  hard-to-reverse decisions (Pocock format), folder created on first use
│   ├── context.md        verified facts, each with its source (don't re-derive)
│   ├── architecture.md   boxes + diagram
│   ├── roadmap.md        phases / checklist - the only task list until the repo is on GitHub
│   └── log.md            LOG - the *why* per session; git log already has the *what*
├── .githooks/pre-commit  secret scan (betterleaks, pinned + checksum) + optional blocklist
├── .github/workflows/secret-scan.yml   full-history scan once on GitHub
└── src/ …             the code
```
Karpathy mapping: `inputs/` = raw · `docs/*` = wiki pages · `CLAUDE.md` = schema + index · `docs/log.md` + git log = log · session end = small ingest · monthly = lint.

## The two rules that make it a wiki
1. **Compile, don't append.** `where-we-are.md` is replaced, not extended. The previous state goes into `docs/log.md` as 2-3 lines. Otherwise it grows to tens of KB and costs context every session.
2. **Record only decisions worth recording.** An ADR only when all three hold: hard to reverse, surprising without context, a real trade-off. A replaced ADR gets `Status: superseded by ADR-NNNN` instead of moving to an archive. Same folder Matt Pocock's skills (`domain-modeling`, `grill-with-docs`) read and write — one place, not two.

## Session end (say "wrap up")
1. Overwrite `docs/where-we-are.md` with the current state (one page).
2. Append 2-3 lines to `docs/log.md`: why, and what we learned.
3. A fact we had to research → `docs/context.md` with its source (Karpathy: file good answers back).
4. A decision that passes the three tests → `docs/adr/NNNN-slug.md`.
5. New pitfall → `CLAUDE.md` → Pitfalls. A pitfall a machine can check → a hook or lint rule instead of prose.

## Context budget
- Root `CLAUDE.md` < 200 lines. Only `@docs/where-we-are.md` is imported; everything else is a pointer with its trigger, read on demand.
- `## Commands` only for what an agent can't find itself (package.json, Makefile): restating the environment is a cache that goes stale.
- Deterministic checks (lint, typecheck, secret scan, tests) belong in hooks/CI, not in prose rules.
- With Matt Pocock's skills: run `/setup-matt-pocock-skills` once per project; choose GitHub Issues as tracker only once the repo is on GitHub (then `roadmap.md` shrinks to milestones).
- Not in the template on purpose: `GLOSSARY.md` (create when the first term is settled), a handoff file (Pocock writes handoffs to `$TMPDIR`, not the repo), `index.md` (worth it from ~100 pages).
