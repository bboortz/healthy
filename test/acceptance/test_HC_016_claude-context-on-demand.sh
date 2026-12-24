#!/bin/sh
# test_HC_016_claude-context-on-demand.sh — Claude context stays small, reachable and true
# Story:  docs/stories/HC-016-claude-context-on-demand.md
# Plan:   docs/plan/HC-016-claude-context-on-demand-plan.md
# CAPs:   docs.claude-context

set -u
pass=0; fail=0
ok()  { pass=$((pass + 1)); }
bad() { fail=$((fail + 1)); echo "FAIL $*"; }

here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
cd "$repo" || exit 1

# A git hook exports these; they would point the fixture's git at the real repo.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_PREFIX

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# check.py <root> — one "<rule>: <detail>" line per problem, nothing when clean.
cat > "$tmp/check.py" <<'PY'
import os, re, sys

BUDGET = 24000  # bytes loaded at launch from this repo; 22 KB when HC-016 landed
os.chdir(sys.argv[1])
files = [os.path.relpath(os.path.join(d, f)) for d, dirs, fs in os.walk(".")
         if not d.startswith("./.git/") for f in fs]
read = lambda p: open(p, encoding="utf-8").read()

def imports(text):
    """@paths Claude Code expands: code spans and fenced blocks are skipped."""
    text = re.sub(r"^```.*?^```", "", text, flags=re.S | re.M)
    text = re.sub(r"`[^`\n]*`", "", text)
    return re.findall(r"(?:^|\s)@([^\s`]+)", text)

# Follow imports from CLAUDE.md; everything reached is loaded at launch.
eager, todo = [], ["CLAUDE.md"]
while todo:
    f = todo.pop()
    if f in eager:
        continue
    eager.append(f)
    for i in imports(read(f)):
        target = os.path.normpath(os.path.join(os.path.dirname(f), i))
        if i[0] in "/~" or target.startswith(".."):
            print(f"external-import: {f} imports {i}")
        elif not os.path.isfile(target):
            print(f"broken-import: {f} imports {i}")
        else:
            todo.append(target)

# Path-scoped rules.
rules = {}
for r in sorted(f for f in files if re.fullmatch(r"\.claude/rules/.*\.md", f)):
    m = re.match(r"---\n(.*?)\n---\n(.*)", read(r), re.S)
    globs = re.findall(r'^\s*-\s*"([^"]+)"', m[1], re.M) if m and "paths:" in m[1] else []
    if not globs:
        print(f"unscoped-rule: {r} has no paths, so it loads at launch")
        eager.append(r)
        continue
    rules[r] = (globs, m[2])
    for g in globs:
        hit = any(f.startswith(g[:-2]) for f in files) if g.endswith("/**") else g in files
        if not hit:
            print(f"dead-glob: {r} matches nothing with {g}")

# Every memory file is loaded at launch or reachable on demand, never both.
table = dict(re.findall(r"^\| `(memory/[^`]+)` \| (.+?) \|$", read("CLAUDE.md"), re.M))
for f in sorted(f for f in files if re.fullmatch(r"memory/[^/]+\.md", f)):
    if f == "memory/MEMORY.md":  # the index itself
        continue
    if f in eager and f in table:
        print(f"double-listed: {f}")
    if f not in eager:
        if f not in table:
            print(f"unreachable: {f} is neither imported nor in the on-demand table")
        if not any(f in body for _, body in rules.values()):
            print(f"no-rule: {f} has no .claude/rules pointer")
for f in table:
    if not os.path.isfile(f):
        print(f"broken-pointer: on-demand table lists {f}")

# A file that cites an on-demand memory file must trigger the rule for it.
for f in ("Dockerfile", "Makefile", "hc.zig", "scripts/build.sh"):
    for mem in table:
        if mem in read(f) and not any(f in g and mem in b for g, b in rules.values()):
            print(f"uncovered-citation: {f} cites {mem}, no rule covers it")

# What loads at launch must be true: named paths and workflows exist.
for f in eager:
    text = read(f)
    for p in re.findall(r"(?<![\w/~.-])((?:\.github|\.githooks|scripts|memory|test)/[\w./*-]*\w)", text):
        if "*" not in p and "NNN" not in p and not os.path.exists(p):
            print(f"stale-path: {f} names {p}")
    for w in re.findall(r"(?<![\w/.-])([\w-]+\.yml)\b", text):
        if w != "docker-compose.yml" and not os.path.exists(f".github/workflows/{w}"):
            print(f"stale-path: {f} names workflow {w}")
    if ".githooks" in text:
        print(f"stale-path: {f} names .githooks")
    if re.search(r"no `dev` branch|branch off `main`|-<slug> from main|PR → `?main`?", text):
        print(f"wrong-branch: {f} sends work to main; work targets dev")

size = sum(os.path.getsize(f) for f in eager)
if size > BUDGET:
    print(f"over-budget: {size} bytes load at launch (budget {BUDGET})")
PY

# ----- Fixture: the context files and what they point at ------------------
fresh() {
  rm -rf "$tmp/r"; mkdir "$tmp/r"
  for p in CLAUDE.md .claude/rules memory .gitignore .github scripts test docs \
           Dockerfile Makefile hc.zig; do
    mkdir -p "$tmp/r/$(dirname "$p")"; cp -R "$p" "$tmp/r/$p"
  done
}
check() { out=$(python3 "$tmp/check.py" "$tmp/r" 2>&1); }
clean() { check; if [ -z "$out" ]; then ok; else bad "$1:"; printf '%s\n' "$out" | sed 's/^/  /'; fi; }
# caught <rule> <label>: the checker must report <rule> after the edit above it
caught() { check; if printf '%s\n' "$out" | grep -q "^$1:"; then ok
           else bad "$2: '$1' not reported: $out"; fi; fresh; }

# ----- Scenario 1 — this repo is clean ------------------------------------
fresh; clean "repo context"

# ----- Scenario 2 — launch context cannot grow back -----------------------
cat memory/testing.md memory/zig-pitfalls.md >> "$tmp/r/memory/project.md"
caught over-budget "eager file grew"
printf '\n@memory/testing.md\n' >> "$tmp/r/CLAUDE.md"
caught double-listed "on-demand file imported again"
echo 'Always loaded.' > "$tmp/r/.claude/rules/new.md"
caught unscoped-rule "rule without paths"

# ----- Scenario 3 — nothing personal or broken is imported ----------------
printf '\n@/home/someone/.claude/X.md\n' >> "$tmp/r/CLAUDE.md"
caught external-import "absolute import"
printf '\nSee @memory/gone.md for more.\n' >> "$tmp/r/CLAUDE.md"
caught broken-import "inline import of a missing file"
# shellcheck disable=SC2016  # literal backticks: a code span is not an import
printf '\nMention `@memory/gone.md` only.\n' >> "$tmp/r/memory/project.md"
check; if printf '%s\n' "$out" | grep -q '^broken-import:'; then bad "code span treated as import"; else ok; fi
fresh

# ----- Scenario 4 — every memory file stays reachable ---------------------
echo '# new' > "$tmp/r/memory/new.md"
caught unreachable "memory file nobody points at"
rm "$tmp/r/.claude/rules/zig.md"
caught no-rule "on-demand file without a rule"
rm "$tmp/r/memory/testing.md"
caught broken-pointer "table row for a deleted file"
sed 's/"hc\.zig"/"gone.zig"/' .claude/rules/zig.md > "$tmp/r/.claude/rules/zig.md"
caught dead-glob "glob that matches nothing"
echo '# see memory/testing.md' >> "$tmp/r/Dockerfile"
caught uncovered-citation "file cites a memory file without a rule"

# ----- Scenario 5 — what loads at launch is true --------------------------
echo 'See scripts/gone.sh.' >> "$tmp/r/memory/workflow.md"
caught stale-path "missing script"
echo 'CI lives in gone.yml.' >> "$tmp/r/CLAUDE.md"
caught stale-path "missing workflow"
# shellcheck disable=SC2016  # literal backticks
echo 'All work branches off `main`. There is no `dev` branch yet.' >> "$tmp/r/memory/code-quality.md"
caught wrong-branch "contradicts the branch flow"

# ----- Scenario 6 — rules are tracked, local Claude settings are not ------
g() { git -C "$tmp/r" "$@"; }
g init -q .; echo '{}' > "$tmp/r/.claude/settings.local.json"
if g check-ignore -q .claude/settings.local.json; then ok; else bad "settings.local.json not ignored"; fi
if g check-ignore -q .claude/rules/zig.md; then bad ".claude/rules is ignored"; else ok; fi

# ---------------------------------------------------------------------------
echo "pass=$pass fail=$fail"
[ "$fail" = 0 ]
