#!/bin/sh
# scripts/test-affected.sh — diff-aware wrapper for `make test-affected`.
# Mirrors shepherd SH-036 pattern; adapted to healthy's two test tiers:
#   1. test/run.sh            — functional TLS/HTTP/idle tests against hc binary
#   2. test/acceptance/test_HC_<N>_*.sh — DD-TGD acceptance tests
#
# Full-run bailouts: Makefile, scripts/build.sh, .github/workflows/**,
# docs/CAPABILITIES.md, scripts/test-affected.sh itself, an empty diff, and a
# base that git cannot diff against. When in doubt this runs more, never less.
#
# Otherwise a changed file selects the acceptance tests that name its path (plus,
# for hc.zig, those that run "$HC"). HC-015.
#
# TEST_AFFECTED_BASE=<ref> overrides the diff base.
#
# Usage:
#   scripts/test-affected.sh           # emit selection + run
#   scripts/test-affected.sh --list    # emit only

set -eu

mode=${1:-run}

base="${TEST_AFFECTED_BASE:-}"
if [ -z "$base" ]; then
  if git rev-parse --verify origin/dev >/dev/null 2>&1; then
    base=$(git merge-base HEAD origin/dev 2>/dev/null || git rev-parse origin/dev)
  elif git rev-parse --verify origin/main >/dev/null 2>&1; then
    base=$(git merge-base HEAD origin/main 2>/dev/null || git rev-parse origin/main)
  else
    base=HEAD
  fi
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
changed="$tmp/changed"
select="$tmp/select"
: > "$select"

# --no-renames: a move lists the old path too, so moving a file out of a
# bailout directory still counts as touching it.
base_ok=1
git diff --name-only --no-renames "$base"...HEAD > "$tmp/raw" 2>/dev/null || base_ok=0
{
  git diff --name-only --no-renames
  git diff --cached --name-only --no-renames
  git ls-files --others --exclude-standard
} >> "$tmp/raw"
sort -u "$tmp/raw" > "$changed"

FULL_RE='^(Makefile|scripts/build\.sh|docs/CAPABILITIES\.md|scripts/test-affected\.sh)$|^\.github/workflows/'

run_functional=0
acceptance_tests=""

# Select the acceptance tests whose text contains the fixed string $1.
select_naming() {
  grep -lF -- "$1" test/acceptance/test_HC_*.sh >> "$select" 2>/dev/null || true
}
# Select story HC-$1's acceptance test, if it has one.
select_story() {
  [ -n "$1" ] || return 0
  ls test/acceptance/test_HC_"$1"_*.sh >> "$select" 2>/dev/null || true
}
# The first 2 acceptance tests (traceability + docs-layout equivalents), for
# paths with no precise mapping.
select_safety_net() {
  # shellcheck disable=SC2012  # test names are plain ASCII by convention
  ls test/acceptance/test_HC_*.sh 2>/dev/null | head -2 >> "$select" || true
}
full_run() {
  echo "test-affected: $1"
  run_functional=1
  acceptance_tests=$(ls test/acceptance/test_HC_*.sh 2>/dev/null || true)
}

if [ "$base_ok" = 0 ]; then
  full_run "full-run (cannot diff against $base)"
elif grep -Eq "$FULL_RE" "$changed"; then
  full_run "full-run (diff touches build/workflow/CAPABILITIES surface)"
elif ! [ -s "$changed" ]; then
  full_run "no changes vs $base — running full suite"
else
  while IFS= read -r f; do
    case "$f" in
      hc.zig)
        run_functional=1
        select_naming "$f"
        # shellcheck disable=SC2016  # literal: tests that execute the binary
        select_naming '"$HC"'
        ;;
      scripts/*.sh|test/run.sh|test/srv.py)
        run_functional=1
        select_naming "$f"
        ;;
      test/acceptance/test_HC_*.sh)
        # A deleted test is in the diff but cannot be run.
        if [ -f "$f" ]; then echo "$f" >> "$select"; else select_safety_net; fi
        ;;
      docs/stories/HC-*.md|docs/plan/HC-*.md)
        select_story "$(echo "$f" | sed -n 's|.*/HC-\([0-9][0-9]*\)-.*|\1|p')"
        ;;
      test/acceptance/fixtures/*)
        # Named by story: fixtures/hc-003/…, fixtures/HC_008_….patch
        select_story "$(echo "$f" | sed -n 's|.*/fixtures/[Hh][Cc][-_]\([0-9][0-9]*\).*|\1|p')"
        select_safety_net
        ;;
      *)
        select_naming "$f"
        select_safety_net
        ;;
    esac
  done < "$changed"

  acceptance_tests=$(sort -u "$select")

  if [ "$run_functional" = 1 ] && [ -z "$acceptance_tests" ]; then
    echo "test-affected: diff-aware (functional-only — binary/scripts touched, no acceptance test affected)"
  elif [ "$run_functional" = 1 ] && [ -n "$acceptance_tests" ]; then
    n=$(printf '%s\n' "$acceptance_tests" | wc -l | tr -d ' ')
    echo "test-affected: diff-aware (functional + $n acceptance test(s))"
  elif [ -n "$acceptance_tests" ]; then
    n=$(printf '%s\n' "$acceptance_tests" | wc -l | tr -d ' ')
    echo "test-affected: diff-aware ($n acceptance test(s) selected from diff)"
  else
    echo "test-affected: no mappable tests from diff"
  fi
fi

# ---- show selection -----------------------------------------------------
[ "$run_functional" = 1 ] && echo "  test/run.sh"
[ -n "$acceptance_tests" ] && printf '%s\n' "$acceptance_tests" | sed 's/^/  /'

[ "$mode" = "--list" ] && exit 0

# ---- run ---------------------------------------------------------------
fail=0

if [ "$run_functional" = 1 ]; then
  echo "→ test/run.sh"
  if ! make -s test; then
    fail=$((fail + 1))
    echo "FAIL test/run.sh (via make test)"
  fi
fi

for t in $acceptance_tests; do
  echo "→ $t"
  if ! sh "$t"; then
    fail=$((fail + 1))
    echo "FAIL $t"
  fi
done

if [ "$fail" != 0 ]; then
  echo "test-affected: $fail failure(s)"
  exit 1
fi
echo "test-affected: all passed"
