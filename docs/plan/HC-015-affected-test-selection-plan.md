---
id: HC-015
slug: affected-test-selection
story: docs/stories/HC-015-affected-test-selection.md
branch: slob/test-affected-workflow-bailout
status: shipped
---

# HC-015 plan — `make test-affected` never silently under-selects

**Story:** [HC-015](../stories/HC-015-affected-test-selection.md)

## Design delta

- `scripts/test-affected.sh`
  - `FULL_RE`: workflows become a prefix match; `scripts/build.sh` replaces `build.zig`.
  - Input: `--no-renames`, plus untracked files. A failed base diff forces a full run.
  - Selection: `grep -lF <path>` over the acceptance tests. `hc.zig` also matches
    `"$HC"`. Fixtures map by the story number in their name.
  - Scratch files live in a `mktemp -d` removed on exit.
- `Makefile`: add the selector to `SHELL_FILES`, so `make lint` checks it.
- `test/acceptance/test_HC_015_affected-test-selection.sh`: edits a throwaway copy of the
  repo and asserts on `--list`; the real tree is never modified.

## Alternatives rejected

| Alternative | Why not |
|---|---|
| Fix only the regex | Leaves the same silent under-selection for scripts, `Dockerfile` and `hc.zig` |
| Hand-written file → test table | Goes stale with each new story; the tests already name their files |
| Exit 2 on a bad base | A full run is safe, and shallow clones without a merge base hit this path too |
| Always run everything | `make check` already does that |

## Breaking changes

- [ ] Yes
- [x] No — developer tooling only. `make test-affected` may run more tests than before.

## Rollout

- [x] README updated — n/a, public contract unchanged
- [x] `memory/project.md` invariants updated — n/a
- [x] `memory/zig-pitfalls.md` entry added — n/a
- [x] Downstream notice — n/a

## Shipping evidence (fill at step 6a)

### Lens 1 — Gherkin coverage

| Scenario (from story §8) | Test pointer | Status |
|---|---|---|
| 1 — build/CI surface forces the full suite | `test/acceptance/test_HC_015_affected-test-selection.sh` scenario 1 | ✅ |
| 2 — a changed file selects the tests that name it | `test/acceptance/test_HC_015_affected-test-selection.sh` scenario 2 | ✅ |
| 3 — hc.zig selects tests that run the binary | `test/acceptance/test_HC_015_affected-test-selection.sh` scenario 3 | ✅ |
| 4 — fixtures and stories select their own story's test | `test/acceptance/test_HC_015_affected-test-selection.sh` scenario 4 | ✅ |
| 5 — untracked files count as changes | `test/acceptance/test_HC_015_affected-test-selection.sh` scenario 5 | ✅ |
| 6 — a deleted test is not selected | `test/acceptance/test_HC_015_affected-test-selection.sh` scenario 6 | ✅ |
| 7 — nothing to diff means run everything | `test/acceptance/test_HC_015_affected-test-selection.sh` scenario 7 | ✅ |
| 8 — run mode propagates the result | `test/acceptance/test_HC_015_affected-test-selection.sh` scenario 8 | ✅ |
| 9 — hygiene | `test/acceptance/test_HC_015_affected-test-selection.sh` scenario 9 | ✅ |

Red first: against the regex-only fix, 17 assertions failed. After this change: 35 pass.

### Lens 2 — Behaviour symmetry

| CAP delivered | ≥1 test? | Exit-code paths tested (0/1/2)? | Status |
|---|---|---|---|
| `workflow.affected-selection` | yes | 0 and 1 (scenario 8); the script has no exit 2 | ✅ |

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

Merged in PR #62. The PR began as a one-line regex fix; checking what else the selector
skipped found the other cases. The script had also never been linted, because
`SHELL_FILES` is a hand-kept list: new scripts must be added to it.
