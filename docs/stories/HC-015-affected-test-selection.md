---
id: HC-015
slug: affected-test-selection
status: in-progress
created: 2026-12-24
owner: @benni
---

# HC-015 — `make test-affected` never silently under-selects

## 1. Who is the consumer?

A `healthy` contributor running `make test-affected` locally before pushing.

## 2. When does the story fire?

After an edit, when the contributor wants a faster answer than `make check`. CI does not
use the selector: its full-check job runs `make check`.

## 3. What does success look like?

`scripts/test-affected.sh --list` names every acceptance test written for the changed
files. If the script cannot tell what is affected, it runs everything and says why.

## 4. How urgent?

- [ ] Security-critical
- [x] Correctness (a green local run that skipped the relevant test)
- [ ] Quality-of-life
- [ ] Size

## 5. Happy path

```
$ echo '# x' >> .github/workflows/ci-branch.yml
$ scripts/test-affected.sh --list      # exit 0
test-affected: full-run (diff touches build/workflow/CAPABILITIES surface)
  test/run.sh
  test/acceptance/test_HC_001_dd-tgd-bootstrap.sh
  … every other acceptance test
```

## 6. Edge cases / failure modes that matter

- A workflow is moved out of `.github/workflows/`: still a workflow change.
- A new test or script is not yet `git add`ed.
- An acceptance test is deleted: it must not be "run".
- `TEST_AFFECTED_BASE` is misspelled, or a shallow clone has no merge base.
- Two checkouts run the selector at the same time.

## 7. Out of scope

- Wiring the selector into CI or a git hook.
- Tracking dependencies between files. Selection matches on paths named in the tests.
- Changing shepherd's copy of the script.
- Any change to `hc` itself, its flags or its exit codes.

## 8. Acceptance (Gherkin → shell assertions)

```gherkin
Scenario: 1 — build/CI surface forces the full suite
  Given a clean checkout
  When  Makefile, scripts/build.sh, scripts/test-affected.sh, docs/CAPABILITIES.md or a workflow changes, or a workflow is moved away
  Then  test/run.sh and every acceptance test are selected

Scenario: 2 — a changed file selects the tests that name it
  When  scripts/verify-changelog.sh, scripts/verify-index-status.sh, scripts/latest-ci-status.jq, Dockerfile or README.md changes
  Then  the acceptance test covering that file is selected

Scenario: 3 — hc.zig selects tests that run the binary
  When  hc.zig changes
  Then  test/run.sh and the HC-006 test are selected, but not the full suite

Scenario: 4 — fixtures and stories select their own story's test
  When  an HC-003 or HC-008 fixture, or the HC-012 story, changes
  Then  that story's acceptance test is selected

Scenario: 5 — untracked files count as changes
  When  a new acceptance test exists but is not staged
  Then  it is selected

Scenario: 6 — a deleted test is not selected
  When  an acceptance test is deleted
  Then  it is not selected and the safety-net tests are

Scenario: 7 — nothing to diff means run everything
  When  the base ref does not exist, or the diff is empty
  Then  the full suite is selected, and a bad base is named in the output

Scenario: 8 — run mode propagates the result
  When  the selected test passes, or fails
  Then  the script exits 0, or 1

Scenario: 9 — hygiene
  Then  the selector uses no fixed /tmp path and `make lint` covers it
```

## 9. Capabilities delivered or extended

- `workflow.affected-selection` — new; diff-aware test selection that errs towards more.
