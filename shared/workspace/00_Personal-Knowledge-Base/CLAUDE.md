# Rules for this knowledge base

What Claude should know about me, so I never explain the same thing twice: who I am, my
people, my devices and accounts, how I work. Same repo on every machine (private git repo,
cloned by the setup's `repos` step). Pattern: Karpathy's LLM Wiki — markdown in git,
maintained by Claude (`../00_AI-Knowledge-Base/05-practices/llm-wiki-pattern.md`).

- `core.md` is loaded in **every** session (imported from `~/.claude/CLAUDE.md`). Keep it under ~60 lines: only what almost every session needs. Everything else goes into a page and gets a pointer in `00-index.md`.
- Read `00-index.md` when a question touches me, my people, devices, accounts or routines — then only the page it points to.
- `inbox/`: raw material (notes, exports) — read only, never edit.
- **"ingest"**: turn an inbox item or something I told you into pages; one fact per place, update the index.
- **"file it"**: when I explain something about myself that isn't here yet, propose the page + line. Ask before writing.
- **"lint"**: contradictions, stale facts (frontmatter `updated`), orphan pages, `core.md` over budget → report + proposals.
- Log every change: `## [YYYY-MM-DD] <ingest|file|lint> | Title` in `log.md`.
- **Work only as a role** ("I work at X as Y"). Colleagues, customers, internal processes and numbers stay in the work world's project docs — this repo is private and lives on private machines. Generalise before filing.
- No secrets, no passwords, no account numbers — write *where* a secret lives (e.g. "1Password, vault Private"), never the value.
