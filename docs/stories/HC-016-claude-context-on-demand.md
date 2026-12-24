---
id: HC-016
slug: claude-context-on-demand
status: in-progress
created: 2026-12-24
owner: @benni
---

# HC-016 — Claude launch context stays small, reachable and true

## 1. Who is the consumer?

A `healthy` maintainer working with Claude Code in this repo.

## 2. When does the story fire?

At every session start, when Claude Code loads `CLAUDE.md` and all its `@imports`, and
when Claude opens a file that has its own guidance.

## 3. What does success look like?

- At most 24 000 bytes load at launch from this repo (about 28 KB before, 22 KB now).
- Every `memory/*.md` file not loaded at launch is in the on-demand table and has a
  `.claude/rules/` pointer that fires for the files it concerns.
- The files loaded at launch name only paths that exist and the right target branch.

## 4. How urgent?

- [ ] Security-critical
- [ ] Correctness
- [x] Quality-of-life (cost per session, and instructions that contradict each other)
- [ ] Size

## 5. Happy path

```
session starts          → CLAUDE.md + project.md, code-quality.md, workflow.md
Claude reads hc.zig     → .claude/rules/zig.md loads → points to memory/zig-pitfalls.md
Claude reads test/…     → .claude/rules/testing.md loads → points to memory/testing.md
```

## 6. Edge cases / failure modes that matter

- Someone re-adds an import, or an always-loaded file grows.
- A new memory file is added and nothing points to it.
- A rule has no `paths:`, so it loads at launch; or its path matches no file.
- An import points outside the repo and works on one machine only.
- A renamed workflow or script leaves a stale name behind.
- A path in a code span is not an import.

## 7. Out of scope

- Rewriting or shortening the content of the memory files beyond stale facts.
- Moving `memory/workflow.md` to on-demand.
- User-level Claude settings.
- Any change to `hc` itself, its flags or its exit codes.
- Testing in CI that a live Claude session loads the rules (needs an account and costs
  tokens; checked by hand, see the plan).

## 8. Acceptance (Gherkin → shell assertions)

```gherkin
Scenario: 1 — the repo's own context is clean
  Given the repo at HEAD
  Then  the context checker reports nothing

Scenario: 2 — launch context cannot grow back
  When  an imported file outgrows the budget, an on-demand file is imported, or a rule has no paths
  Then  the checker reports it

Scenario: 3 — nothing personal or broken is imported
  When  an import is absolute or its target is missing
  Then  the checker reports it, but ignores paths in code spans

Scenario: 4 — every memory file stays reachable
  When  a memory file has no table row or rule, a row or glob points at nothing, or a file cites a memory file no rule covers
  Then  the checker reports it

Scenario: 5 — what loads at launch is true
  When  it names a missing script or workflow, or sends work to main
  Then  the checker reports it

Scenario: 6 — rules are tracked, local settings are not
  Then  git ignores .claude/settings.local.json but not .claude/rules/zig.md
```

## 9. Capabilities delivered or extended

- `docs.claude-context` — new; small, reachable and accurate launch context.
