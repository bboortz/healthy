---
id: HC-016
slug: claude-context-on-demand
story: docs/stories/HC-016-claude-context-on-demand.md
branch: docs/claude-context-diet
status: shipped
---

# HC-016 plan — Claude launch context stays small, reachable and true

**Story:** [HC-016](../stories/HC-016-claude-context-on-demand.md)

## Design delta

- `CLAUDE.md`: import only `project.md`, `code-quality.md` and `workflow.md`; list
  `testing.md` and `zig-pitfalls.md` in a "Read on demand" table; drop the import of a
  personal file by absolute path.
- `.claude/rules/{testing,zig}.md`: path-scoped pointers. `zig.md` also covers
  `Dockerfile`, which cites the pitfalls.
- `.gitignore`: track `.claude/rules/` only.
- Stale facts in the launch files: target branch, workflow names, `.githooks/`, and which
  gates the pre-push hook runs.
- `test/acceptance/test_HC_016_claude-context-on-demand.sh`: one checker, run on a copy of
  the repo, then on copies broken on purpose to prove each rule fires.

## Alternatives rejected

| Alternative | Why not |
|---|---|
| Keep importing everything | Every session pays for guidance it may not need |
| Put the guidance into the rules files | Splits it over two places; `memory/` stays the single source |
| Also move `workflow.md` to on-demand | Largest saving left (7.8 KB), but it applies to every change; a separate decision |
| Add the checker to `check-docs` | That target's members are a fleet contract (SH-066); CI already runs acceptance tests |

## Breaking changes

- [ ] Yes
- [x] No — documentation and tests only.

## Rollout

- [x] README updated — n/a, public contract unchanged
- [x] `memory/project.md` invariants updated — n/a
- [x] `memory/zig-pitfalls.md` entry added — n/a
- [x] Downstream notice — n/a

## Shipping evidence (fill at step 6a)

### Lens 1 — Gherkin coverage

| Scenario (from story §8) | Test pointer | Status |
|---|---|---|
| 1 — the repo's own context is clean | `test/acceptance/test_HC_016_claude-context-on-demand.sh` scenario 1 | ✅ |
| 2 — launch context cannot grow back | `test/acceptance/test_HC_016_claude-context-on-demand.sh` scenario 2 | ✅ |
| 3 — nothing personal or broken is imported | `test/acceptance/test_HC_016_claude-context-on-demand.sh` scenario 3 | ✅ |
| 4 — every memory file stays reachable | `test/acceptance/test_HC_016_claude-context-on-demand.sh` scenario 4 | ✅ |
| 5 — what loads at launch is true | `test/acceptance/test_HC_016_claude-context-on-demand.sh` scenario 5 | ✅ |
| 6 — rules are tracked, local settings are not | `test/acceptance/test_HC_016_claude-context-on-demand.sh` scenario 6 | ✅ |

Red first: against the PR before this change the checker reported 9 problems in the launch
files. Now it reports none, and 17 assertions pass.

Live check (Claude Code 2.1.358, `claude -p` with an `InstructionsLoaded` hook logging every
file): only the three core files load at launch. Reading `hc.zig` or `Dockerfile` adds
`zig.md`; reading `test/run.sh` adds `testing.md`.

### Lens 2 — Behaviour symmetry

| CAP delivered | ≥1 test? | Exit-code paths tested (0/1/2)? | Status |
|---|---|---|---|
| `docs.claude-context` | yes | n/a — no binary or script; each checker rule has a failing case | ✅ |

### Lens 3 — Self-consistency

| Check | Status |
|---|---|
| Story obeys its own §7 (out-of-scope) — no scope creep | ✅ |
| New CAPs listed in §9 all appear in `docs/CAPABILITIES.md` | ✅ |
| If `TLS=0` path touched: `TLS=0 make build && make test` green | n/a |
| If cross-target path touched: `make cross` green | n/a |
| `make verify-traceability` green | ✅ |
| Size budget within ±5% of README table (or justified above) | ✅ `hc.zig` unchanged |

## Post-merge notes

Merged in PR #61. Stale facts had survived in the launch files because nothing checked
them. The test now does, but only for paths, workflow names and the target branch.
