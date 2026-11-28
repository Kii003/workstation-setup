# {{PROJECT}}

<!-- Schema + index of this project's mini wiki. Keep < 200 lines. Standard: 00_AI-Knowledge-Base/05-practices/project-standard.md -->

## What this is
<2 sentences: purpose, who uses it.>

## Stack
<language, framework, database, deploy target>

## Commands
<!-- Optional. Only commands an agent can't find in package.json / Makefile / README, or that differ from the usual. Delete the section if there are none. -->

## Hard limits
- `inputs/` is read-only. Results go into new files.
- Secrets come from <!-- 00_Shared/_secrets/<service>.env via .env.tpl / password manager -->. Never print them.
- Every commit runs `.githooks/pre-commit` (secret scan). Never `--no-verify`.

## Pitfalls
<What already went wrong here. The most valuable section - add to it the moment something breaks.>

## Docs (read when the trigger applies)
- Before changing components, data flow or external services → `docs/architecture.md`
- Before re-deriving a fact about the domain, an API or the data → `docs/context.md`
- Before reversing something that looks odd → `docs/adr/` (if it exists)
- When planning what's next → `docs/roadmap.md` (the only task list until the repo is on GitHub; then issues)
- When you need to know why something happened → `docs/log.md`

## Current state
@docs/where-we-are.md

## Session end ("wrap up")
- Overwrite `docs/where-we-are.md` (one page, compiled - don't append).
- `docs/log.md`: 2-3 lines - *why* this session went the way it did, and what we learned (git log already has the *what*).
- A fact we researched → `docs/context.md` with its source.
- A decision that is hard to reverse, surprising without context **and** a real trade-off → new `docs/adr/NNNN-slug.md` (create the folder on first use). Others: skip.
- New pitfall → above.
