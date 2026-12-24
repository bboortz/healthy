#!/bin/sh
# test_HC_015_affected-test-selection.sh — test-affected never silently under-selects
# Story:  docs/stories/HC-015-affected-test-selection.md
# Plan:   docs/plan/HC-015-affected-test-selection-plan.md
# CAPs:   workflow.affected-selection

set -u
pass=0; fail=0
ok()  { pass=$((pass + 1)); }
bad() { fail=$((fail + 1)); echo "FAIL $*"; }

here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
cd "$repo" || exit 1

# A git hook exports these; they would point the fixture's git at the real repo.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_PREFIX

# ----- Fixture: the tracked tree, committed into a throwaway repo ----------
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fx="$tmp/repo"
mkdir "$fx"
for p in Makefile VERSION LICENSE README.md CHANGELOG.md Dockerfile hc.zig \
         .github docs scripts test; do
  cp -R "$p" "$fx/"
done
cd "$fx" || exit 1
g() { git -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false \
          -c core.hooksPath=/dev/null "$@"; }
g init -q . && g add -A && g commit -qm base || { echo "FAIL fixture setup"; exit 1; }

all=$(ls test/acceptance/test_HC_*.sh | wc -l | tr -d ' ')
export TEST_AFFECTED_BASE=HEAD

reset() { g reset -q --hard && g clean -fdq; }
list()  { out=$(sh scripts/test-affected.sh --list 2>&1); rc=$?
          n=$(printf '%s\n' "$out" | grep -c '^  test/acceptance/test_HC_'); }
touch_file() { echo "# touched" >> "$1"; }

# full <label>: the last list() must be every acceptance test + test/run.sh
full() {
  if [ "$rc" = 0 ] && [ "$n" = "$all" ] && printf '%s\n' "$out" | grep -qx '  test/run.sh'
  then ok; else bad "$1: want full run ($all), got rc=$rc n=$n: $out"; fi
}
# narrow <label>: fewer than everything (guards against 'always run it all')
narrow() { if [ "$rc" = 0 ] && [ "$n" -lt "$all" ]; then ok
           else bad "$1: want narrow selection, got rc=$rc n=$n/$all"; fi; }
has()  { if printf '%s\n' "$out" | grep -q "^  $2"; then ok
         else bad "$1: '$2' not selected: $out"; fi; }
hasnt() { if printf '%s\n' "$out" | grep -q "^  $2"; then bad "$1: '$2' wrongly selected"
          else ok; fi; }

# ----- Scenario 1 — build/CI surface forces the full suite -----------------
for f in Makefile scripts/build.sh scripts/test-affected.sh docs/CAPABILITIES.md \
         .github/workflows/ci-branch.yml .github/workflows/ci-release.yml; do
  touch_file "$f"; list; full "$f"; reset
done
# Moving a workflow away is a workflow change too.
g mv .github/workflows/ci-nightly.yml docs/ci-nightly.yml
list; full "workflow renamed away"; reset

# ----- Scenario 2 — a changed file selects the tests that name it ----------
touch_file scripts/verify-changelog.sh; list
narrow verify-changelog.sh; has verify-changelog.sh test/acceptance/test_HC_002_
has verify-changelog.sh test/run.sh; reset
touch_file scripts/verify-index-status.sh; list
has verify-index-status.sh test/acceptance/test_HC_013_; reset
touch_file scripts/latest-ci-status.jq; list
has latest-ci-status.jq test/acceptance/test_HC_003_; reset
touch_file Dockerfile; list
narrow Dockerfile; has Dockerfile test/acceptance/test_HC_007_; reset
touch_file README.md; list
has README.md test/acceptance/test_HC_004_; reset

# ----- Scenario 3 — hc.zig selects acceptance tests that run the binary ----
touch_file hc.zig; list
narrow hc.zig; has hc.zig test/run.sh; has hc.zig test/acceptance/test_HC_006_; reset

# ----- Scenario 4 — fixtures and stories select their own story's test -----
touch_file test/acceptance/fixtures/HC_008_ok_small.patch; list
narrow fixture-008; has fixture-008 test/acceptance/test_HC_008_; reset
touch_file test/acceptance/fixtures/hc-003/empty.json; list
has fixture-003 test/acceptance/test_HC_003_; reset
touch_file docs/stories/HC-012-sh055-check-docs.md; list
narrow story-012; has story-012 test/acceptance/test_HC_012_; reset

# ----- Scenario 5 — untracked files count as changes -----------------------
echo 'exit 0' > test/acceptance/test_HC_999_new.sh
touch_file LICENSE; list
has untracked test/acceptance/test_HC_999_new.sh
if [ "$n" -le "$all" ]; then ok; else bad "untracked: ran everything"; fi; reset

# ----- Scenario 6 — a deleted test is not selected, safety net runs --------
g rm -q test/acceptance/test_HC_012_check_docs.sh; list
narrow deleted; hasnt deleted test/acceptance/test_HC_012_
has deleted test/acceptance/test_HC_001_; reset

# ----- Scenario 7 — an undiffable base runs everything, and says so --------
touch_file hc.zig
TEST_AFFECTED_BASE=no-such-ref; list; full bad-base
if printf '%s\n' "$out" | grep -q "cannot diff against no-such-ref"; then ok
else bad "bad-base: no reason given"; fi
TEST_AFFECTED_BASE=HEAD; reset
list; full "empty diff"

# ----- Scenario 8 — run mode propagates pass/fail --------------------------
t=test/acceptance/test_HC_012_check_docs.sh
echo 'exit 0' > "$t"; sh scripts/test-affected.sh >/dev/null 2>&1; rc=$?
if [ "$rc" = 0 ]; then ok; else bad "run mode: passing test gave rc=$rc"; fi
echo 'exit 1' > "$t"; sh scripts/test-affected.sh >/dev/null 2>&1; rc=$?
if [ "$rc" = 1 ]; then ok; else bad "run mode: failing test gave rc=$rc"; fi
reset

# ----- Scenario 9 — no fixed scratch paths; selector is linted -------------
if grep -q '/tmp/' scripts/test-affected.sh; then bad "selector uses fixed /tmp paths"; else ok; fi
if sed -n '/^SHELL_FILES/,/[^\\]$/p' "$repo/Makefile" | grep -q 'scripts/test-affected\.sh'
then ok; else bad "scripts/test-affected.sh missing from SHELL_FILES (never shellchecked)"; fi

# ---------------------------------------------------------------------------
echo "pass=$pass fail=$fail"
[ "$fail" = 0 ]
