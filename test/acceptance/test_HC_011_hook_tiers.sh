#!/bin/sh
# test_HC_011_hook_tiers.sh — hook-commit + hook-push fleet-tier wrappers (HC-011 / SH-042)
# Story:  docs/stories/HC-011-sh042-hook-tiers.md
# Plan:   docs/plan/HC-011-sh042-hook-tiers-plan.md
# CAPs:   shepherd.hook-commit, shepherd.hook-push

set -u
pass=0; fail=0

assert_rc() { want=$1; shift; "$@" >/dev/null 2>&1; rc=$?
  if [ "$rc" = "$want" ]; then pass=$((pass + 1))
  else fail=$((fail + 1)); echo "FAIL want=$want got=$rc: $*"; fi; }

assert_grep() { needle=$1; shift
  if "$@" 2>&1 | grep -Fq -- "$needle"; then pass=$((pass + 1))
  else fail=$((fail + 1)); echo "FAIL output missing '$needle' from $*"; fi; }

here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
cd "$repo" || exit 1

# ----- Scenario 1 — hook-commit + hook-push declared .PHONY ---------------
# Line-continuation tolerant: fold logical .PHONY: line to one line then grep.
phony=$(awk '/^\.PHONY:/{flag=1} flag{printf "%s ", $0; if ($0 !~ /\\$/) {print ""; flag=0}}' Makefile)
if printf '%s' "$phony" | grep -Fq "hook-commit"; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL .PHONY missing hook-commit"; fi
if printf '%s' "$phony" | grep -Fq "hook-push";   then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL .PHONY missing hook-push"; fi

# ----- Scenario 2 — dry-run resolves without executing recipes ------------
assert_rc 0 make -n hook-commit
assert_rc 0 make -n hook-push

# ----- Scenario 3 — hook-commit dry-run invokes the commit steps ----------
# COMMIT_STEPS = zig-fmt shell-lint secret-scan-staged (SH-065 thin+fast tier).
# verify-traceability is NOT a commit step — it is a drift check and runs at
# pre-push via check-docs (Scenario 4). The recipe expands to the underlying
# commands, so match those markers.
assert_grep "zig fmt --check"         make -n hook-commit
assert_grep "shellcheck"              make -n hook-commit
assert_grep "scripts/secret-scan.sh staged" make -n hook-commit

# ----- Scenario 4 — hook-push dry-run invokes the fast push steps ----------
# PUSH_STEPS = lint check-docs (SH-064 fast tier): lint (zig-fmt + shell-lint)
# leads; check-docs bundles the traceability + version + changelog gates.
# build + test stay in BRANCH_STEPS (ci-branch) and must NOT EXECUTE on pre-push.
assert_grep "scripts/verify-traceability.sh"   make -n hook-push
assert_grep "scripts/verify-version-bumped.sh" make -n hook-push
assert_grep "scripts/verify-changelog.sh"      make -n hook-push
# Heavy steps must not EXECUTE on the fast push tier. Match the build recipe's
# invocation — `scripts/build.sh` as a command (end-of-line / trailing ';') —
# NOT its mere appearance as a shellcheck target inside the shell-lint file list
# (lint legitimately leads the push tier and lints every shell script).
if make -n hook-push 2>&1 | grep -Eq -- 'scripts/build\.sh;?[[:space:]]*$'; then
  fail=$((fail + 1)); echo "FAIL hook-push must not EXECUTE scripts/build.sh (fast tier)"
else pass=$((pass + 1)); fi
if make -n hook-push 2>&1 | grep -Fq -- "./test/run.sh"; then
  fail=$((fail + 1)); echo "FAIL hook-push must not run ./test/run.sh (fast tier)"
else pass=$((pass + 1)); fi

# ----- Scenario 5 — docs link resolves ------------------------------------
assert_rc 0 test -f docs/stories/HC-011-sh042-hook-tiers.md
assert_rc 0 test -f docs/plan/HC-011-sh042-hook-tiers-plan.md

# ---------------------------------------------------------------------------
echo "pass=$pass fail=$fail"
[ "$fail" = 0 ]
