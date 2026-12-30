# Changelog

All notable changes to `healthy` are recorded here. The format is based on
[Keep a Changelog](https://keepachangelog.com/) and this project follows
[Semantic Versioning](https://semver.org/).

## [v0.7.33] — 2026-12-30 — fix(ci): no Broken pipe message from the secret scan

### Fixed

- `scripts/secret-scan.sh` no longer prints `tr: write error: Broken pipe` in CI and some hooks. The scan results were
  right. Shepherd is repinned to `v0.13.6-rc18`.

## [v0.7.32] — 2026-12-30 — fix(ci): secret scan refuses a config without rules

### Security

- Update of `scripts/secret-scan.sh`: it now refuses a `.gitleaks.toml` that has lost the built-in rules. Without
  `useDefault = true` gitleaks has no rules, and every scan said "clean". Shepherd is repinned to `v0.13.6-rc17`.

## [v0.7.31] — 2026-12-30 — fix(ci): secret gate that blocks committed secrets

### Security

- Secret gate from shepherd SH-075 (`scripts/secret-scan.sh`). The old pre-push hook ran `gitleaks --staged`, and nothing is
  staged at push time, so a committed secret passed. Now every pushed commit and every commit of a PR is scanned, and the
  nightly scans the full history, also when its tests fail. Shepherd is repinned to `v0.13.6-rc16`, whose fix agent may not edit the gate's files.

## [v0.7.30] — 2026-12-26 — docs(docker): point the builder PROMISES comment at forge's current path

### Fixed

- `Dockerfile` builder-stage comment: forge's Zig builder contract lives at
  `images/builder/zig-trixie/PROMISES.yaml` (the old
  `images/forge-builder-zig-trixie/` directory no longer exists in forge).
  Comment only; the image reference is unchanged.

## [v0.7.29] — 2026-12-25 — chore: repin shepherd to v0.13.6-rc14

### Security

- Repinned the shepherd reusable workflows (`shepherd.yml`, `shepherd-gates.yml`)
  to `v0.13.6-rc14` (`af454e3`). The auto-merge gates now judge an agent PR from trusted data: only version changes of npm packages
  already in use can merge on their own, everything else needs a human (bboortz/shepherd#99).

## [v0.7.28] — 2026-12-25 — fix(ci): pass shepherd-gates event fields via env

### Security

- `shepherd-gates.yml` `resolve-pr`: PR label names and event fields now reach the
  script through `env:` instead of `${{ }}` pasted into `run:`, so a label name
  containing a quote can no longer inject shell into a job that holds the workflow
  token. The label check is now an exact match (a `not-shepherd-agent` label no
  longer counts), and the job runs with `pull-requests: read` only. Synced from
  bboortz/shepherd#98.

## [v0.7.27] — 2026-12-25 — docs(hc): point the embedded-CA comment at scripts/build.sh

### Fixed

- `hc.zig` header: the embedded CA is set with `CA=path/to/ca.pem scripts/build.sh`
  (or `make build CA=…`). The comment named a `-Dca=` flag, which does not exist:
  healthy has no `build.zig`, and `scripts/build.sh` writes the CA into the
  `embedded_ca` module itself.

## [v0.7.26] — 2026-12-24 — chore: repin shepherd to v0.13.6-rc13

### Security

- Repinned the shepherd reusable workflows (`shepherd.yml`, `shepherd-gates.yml`)
  to `v0.13.6-rc13` (`0c524c4`). Closes ways for a crafted fix diff to run code after the sandbox or get past the file and size limits (bboortz/shepherd#96).

## [v0.7.25] — 2026-12-24 — chore: repin shepherd to v0.13.6-rc12

### Changed

- Repinned the shepherd reusable workflows (`shepherd.yml`, `shepherd-gates.yml`)
  to `v0.13.6-rc12` (`7d8db30`). From this version on, the pin also selects shepherd's scripts;
  before, they always came from shepherd's `dev` branch.

## [v0.7.24] — 2026-12-24 — chore: repin shepherd to v0.13.6-rc11

### Changed

- Repinned the shepherd reusable workflows (`shepherd.yml`, `shepherd-gates.yml`)
  to `v0.13.6-rc11` (`8c6cbd9`).

## [v0.7.23] — 2026-12-24 — fix: HC-007 probes a local TLS server

### Fixed

- The HC-007 acceptance test no longer calls `https://api.github.com/`, which
  failed CI at random with `BadStatus` even after the retry added in v0.7.19.
  The built image now probes a throwaway TLS 1.3 server on the host.
- The probe verifies the server against a private CA instead of using `-k`, and
  the test also checks that a 503 and a wrong CA both exit 1.

## [v0.7.22] — 2026-12-24 — docs: mark HC-013, HC-015 and HC-016 shipped

### Changed

- HC-013, HC-015 and HC-016 are merged; story, plan and `INDEX.md` now say `shipped`.

## [v0.7.21] — 2026-12-24 — docs(HC-016): load Claude memory files on demand

### Changed

- Claude Code context diet: `CLAUDE.md` now imports only the core `memory/` files; the rest are read on
  demand through an index table and path-scoped `.claude/rules/`. `@imports` load in full at launch, so this
  cuts per-session project context from about 28 KB to 22 KB. The on-demand
  files are unchanged.
- `Dockerfile` now triggers the Zig pitfalls pointer too: it cites that file.

### Fixed

- The files loaded at launch contradicted each other and the repo: three files sent work to `main`
  (it targets `dev`), and `ci.yml`, `release.yml` and `.githooks/` no longer exist. `memory/workflow.md`'s
  gate table now shows what the pre-push hook really runs.

### Added

- HC-016 story, plan, acceptance test and the `docs.claude-context` CAP: a 24 000-byte launch budget, no
  external or broken imports, every memory file reachable, and no stale paths.

## [v0.7.20] — 2026-12-24 — fix(HC-015): test-affected never silently under-selects

### Fixed

- `scripts/test-affected.sh`: a change under `.github/workflows/` now forces
  the full suite, as the header always said. The `\.github/workflows/`
  alternative sat inside the `^(…)$` group, so it only matched the literal
  path `.github/workflows/` and every real workflow edit fell through to the
  narrow selection. Moving a workflow elsewhere counts too.
- `scripts/build.sh` replaces the `build.zig` bailout: healthy has no
  `build.zig`, and `scripts/build.sh` is what builds `hc`.
- A changed file now selects the acceptance tests that name it. Before,
  `scripts/verify-changelog.sh`, `Dockerfile` or `README.md` skipped the tests
  written for them, and `hc.zig` skipped the HC-006 `hc idle` test.
- Untracked files count as changes; a deleted acceptance test is no longer
  "run" (and failed); a base git cannot diff against runs everything instead
  of ignoring the committed changes.
- Scratch files use `mktemp -d` instead of fixed `/tmp/hc-affected-*` paths,
  so parallel runs cannot overwrite each other.
- `scripts/check-commit-msg.sh`: here-strings instead of `printf | grep -q`, so
  `make lint` passes on shellcheck versions that report SC2337.

### Added

- HC-015 story, plan, acceptance test and the `workflow.affected-selection` CAP.
- `make lint` now shellchecks `scripts/test-affected.sh`; it was missing from
  `SHELL_FILES`.

## [v0.7.19] — 2026-12-12 — fix: HC-007 probe retries once and logs rc

### Fixed

- `test_HC_007_build-from-source.sh`: the runtime probe against the external
  `https://api.github.com/` retries once after 5 s and, on failure, prints the
  exit code and output instead of discarding them. ci-nightly failed
  intermittently on this probe (2026-12-07, 2026-12-12) with green nights in
  between and no code change; see #58.

## [v0.7.18] — 2026-12-07 — chore: repin shepherd to v0.13.6-rc10

### Changed

- Pin shepherd reusable workflows to v0.13.6-rc10 (cfc330b). Fleet
  pin-currency sweep; clears the fleet-audit Pin-behind warning.

## [v0.7.17] — 2026-12-01 — chore: repin shepherd to v0.13.6-rc8

### Changed

- Pin shepherd reusable workflows to v0.13.6-rc8 (a115904). Fleet
  pin-currency sweep; clears the fleet-audit Pin-behind warning.

## [v0.7.16] — 2026-12-01 — chore(SH-065/SH-066): converge commit tier + check-docs membership

### Changed

- Fleet-contract convergence driven by shepherd SH-065 (commit tier) and SH-066
  (check-docs membership). `COMMIT_STEPS` is now the canonical thin+fast tier:
  dropped `verify-traceability` (a drift check — it moves to the push tier via
  `check-docs`) and added `secret-scan-staged` (a fast `gitleaks … --staged`
  commit gate, new Makefile target). `PUSH_STEPS` gains a leading `lint`
  (`lint check-docs`).
- `.pre-commit-config.yaml` rewired to the canonical split: the pre-commit stage
  now runs `make hook-commit` (plus the file-filtered memory-size guard); the
  gitleaks framework hook moves to **pre-push only** as the `--no-verify` safety
  net. Commit-stage secret coverage is `COMMIT_STEPS/secret-scan-staged`.
- `check-docs` already fired traceability + index-status + changelog, so it
  satisfies the SH-066 membership contract unchanged.
- Verified: `shepherd-bump --verify-{precommit,secret-scan,prepush,contract}`
  all exit 0.

## [v0.7.15] — 2026-12-01 — feat(HC-014): standardize onto fleet canonical verify-changelog

### Changed

- Replaced `scripts/verify-changelog.sh`'s stricter stamped-heading-only check
  with the fleet canonical implementation (SH-063,
  `~/git/shepherd/scripts/verify-changelog.sh`): PASS when the current
  `VERSION` has a stamped `## [v<VERSION>]` heading in `CHANGELOG.md` OR a
  non-empty `## [Unreleased]` section. Bypass env var renamed
  `HEALTHY_SKIP_CHANGELOG=1` → `SKIP_CHANGELOG=1` to match the canonical
  script; updated `.pre-commit-config.yaml`, `Makefile` help text, and
  `docs/CAPABILITIES.md` accordingly. healthy keeps stamping
  `## [v<version>]` per release, so this is a widening, not a weakening, of
  the gate.

## [v0.7.14] — 2026-11-30 — chore: repin shepherd to v0.13.6-rc4

### Changed

- Repinned shepherd reusable workflows (`shepherd.yml`, `shepherd-gates.yml`)
  to `v0.13.6-rc4` (`f88556ef`), the SH-061 fleet-audit dep-prs-warning
  release. Fleet pin-currency sweep; clears the fleet-audit Pin-behind warning.

## [v0.7.13] — 2026-11-29 — chore: repin shepherd to v0.13.6-rc3

### Changed

- Repinned shepherd reusable workflows (`shepherd.yml`, `shepherd-gates.yml`)
  to `v0.13.6-rc3` (`e88282e9`), the SH-060 fleet-audit hardening release.
  Fleet pin-currency sweep; clears the fleet-audit Pin-behind warning.

## [v0.7.12] — 2026-11-29 — chore: repin shepherd to v0.13.6-rc2

### Changed

- Repinned shepherd reusable workflows (`shepherd.yml`, `shepherd-gates.yml`)
  to `v0.13.6-rc2` (`2b30a80`), picking up the SH-059 gitleaks-system
  `pass_filenames: false` template fix. Fleet pin-currency sweep.

## [v0.7.11] — 2026-11-29 — fix(HL): gitleaks-system pass_filenames

### Fixed

- `gitleaks-system` pre-commit hook: added `pass_filenames: false`.
  Upstream's `gitleaks-system` id omits it (unlike `gitleaks` /
  `gitleaks-docker`), so the framework appended staged filenames to
  `gitleaks git ... --staged` (≤1 positional arg), dying with
  `accepts at most 1 arg(s)` and blocking every file-staging commit.
  Fleet SH-059 fix; shepherd template updated too.

## [v0.7.10] — 2026-11-29 — feat(HL): pre-push on the fast make hook-push tier

### Changed

- Pre-push gate now runs `make hook-push` instead of the heavy `make check`.
  `PUSH_STEPS` tightened to `check-docs` (which already bundles
  verify-index-status + verify-traceability + verify-version-bumped +
  verify-changelog); `build` + `test` dropped from pre-push — they run
  server-side in ci-branch via `BRANCH_STEPS`, so no merge-gate coverage is
  lost and the local push gate drops from ~2 min to <=20 s. Satisfies
  `shepherd-bump --verify-prepush` + fleet-audit `probe_prepush`.
  gitleaks secret-scan + standalone version/changelog pre-push gates unchanged.

## [v0.7.9] — 2026-11-29 — chore: re-pin shepherd caller to v0.13.4-rc1

### Changed

- Re-pinned `shepherd.yml` + `shepherd-gates.yml` reusable-workflow refs from `4b32deb` to `5c6befef` (shepherd v0.13.4-rc1). Clears the `Pin behind v0.13.4-rc1` warning from fleet-audit 2026-11-29.

## [v0.7.8] — 2026-11-28 — chore: adopt SH-059 gitleaks secret-scan hook

### Added

- Native gitleaks pre-commit hook (`repo: gitleaks/gitleaks` @ v8.30.1) at `stages: [pre-commit, pre-push]` — fleet secret-scan gate (SH-059). Scans staged content at commit.

## [v0.7.7] — 2026-11-28 — chore: re-pin shepherd caller to v0.12.0-rc1

### Changed

- Re-pinned `shepherd.yml` + `shepherd-gates.yml` reusable-workflow refs from `a0733f7` to `4b32deb` (shepherd v0.12.0-rc1). Fleet-audit pin-freshness drift; brings healthy up to the current shepherd Action (SH-057 fleet-audit + SH-058 verify-shipped-status era).

## [v0.7.6] — 2026-11-24

### Added

- **SH-056 verify-index-status script + check-docs wiring (HC-013).** Ships `scripts/verify-index-status.sh` byte-identical to shepherd's reference (PR #59, SH-056) — catches `docs/stories/INDEX.md` row status ≠ story frontmatter status, and missing INDEX rows for shipped+ stories. New `verify-index-status` Makefile target wired into `check-docs` prerequisites (front position; cheap check fails fast). INDEX.md reshaped to shepherd's shared `| ID | Status | Slug | Title |` column order so the shared script's status-column parser works byte-identically. Stale frontmatter for HC-009..HC-012 synced to `shipped` (their ship commits already exist on `main`/`dev`). New CAP `shepherd.verify-index-status`.

## [v0.7.5] — 2026-11-23

### Added

- **SH-055 check-docs fleet-tier wrapper (HC-012).** Adds a `check-docs` Makefile target that delegates to healthy's three existing docs-drift targets (`verify-traceability`, `verify-version-bumped`, `verify-changelog`). Purely additive — no new logic, no step renames. Added to `PUSH_STEPS` (near front) and to a new `BRANCH_STEPS` variable so pre-push + ci-branch both exercise docs drift. Mirrors shepherd's shared contract (PR #58, SH-055). New CAP `shepherd.check-docs`.

## [v0.7.4] — 2026-11-23

### Fixed

- **ci-patch artifact-absent fallback.** When `release-sha-<commit>` isn't present (e.g. a `ci-release` promotion that bypassed `ci-branch`, or any commit without a prior PR), ci-patch now installs Zig 0.17.1 via pipx so `make ci-patch → smoke → test → build` can rebuild locally instead of failing with `zig: not found` (exit 127). Preserves build-once-promote when the artifact IS present; falls back gracefully when it's not. Root cause of run 45248730845 and three prior failures on `dev`.

## [v0.7.3] — 2026-11-23

### Added

- **SH-042 hook-commit + hook-push fleet tiers (HC-011).** Adds two canonical fleet-tier Makefile wrappers — `hook-commit` (~15 s commit-stage gate) and `hook-push` (~2 min push-stage gate). Repo-native step names stay in `COMMIT_STEPS` (`zig-fmt shell-lint verify-traceability`) and `PUSH_STEPS` (`build test verify-version-bumped verify-changelog`); the wrappers only depend on them. No step renames, no step moves, strictly additive. Mirrors shepherd's shared contract (PR #51, SH-042). New CAPs `shepherd.hook-commit`, `shepherd.hook-push`.

## [v0.7.2] — 2026-11-22

### Added

- **SH-029 fleet branching convergence (HC-010).** Adds `ci-release-promote` Makefile target (FF main to dev + tag from VERSION) + `.github/workflows/ci-release.yml` (SHA-pinned, `ref: dev` checkout, 15-min cap). Mirrors shepherd's shared contract. Post-merge: operator flips GitHub default branch to `dev`. Existing build / test / cross / lint / check recipes unchanged. New CAP `shepherd.branching-convergence`.

## [v0.2.3] — 2026-11-22

### Added

- **Shepherd dev-cycle contract (HC-009).** Makefile exposes eight canonical contract targets (`build`, `test`, `test-affected`, `smoke`, `release-artifacts`, `ci-branch`, `ci-patch`, `ci-release`, `ci-nightly`). Healthy becomes the reference implementation of the shared shape per SH-014 / SH-019 / SH-025 ([shepherd PR #23](https://github.com/bboortz/shepherd/pull/23)). All new targets are additive aliases; zero behaviour change. New CAP `build.shepherd-contract`.


All notable changes to `healthy` are recorded here. The format is based on
[Keep a Changelog](https://keepachangelog.com/) and this project follows
[Semantic Versioning](https://semver.org/).

## [v0.2.2] — 2026-11-21

### Changed

- **shepherd-poc back-port.** Pulls four hardening fixes from `bboortz/ham-radio-compass` (the 3rd R0 pilot where the agent actually had findings to work with). Healthy has zero third-party deps so the net runtime effect here is nil, but keeping all three pilots on byte-identical scripts means one bug-fix site per issue. Changes:
  - `agent-call.sh` — pre-filter to the single highest-severity finding; include the current manifest content in the prompt (≤ 8 KB); reframe as "manifest only, lockfile regen deterministically after".
  - `validate.sh` — path-aware size cap: lockfile paths exempt (safe by construction since they're regenerated by npm/pip/go, not the agent).
  - `open-pr.sh` — strict → recount → recount+3way cascade when `git apply`-checking the agent's diff (LLMs chronically miscount hunk lines); tolerant `gh pr create` that skips labels the repo doesn't have.
  - `regen-lockfile.sh` (new) — deterministic lockfile regen. Applies the agent's manifest diff; runs `npm install --package-lock-only --ignore-scripts`; captures combined diff. pip and Go are stubbed for R1.
- **Workflow** — `.github/workflows/shepherd-poc.yml` now wires the hybrid flow: Validate (manifest-only) → Setup Node → Regenerate lockfile → Validate (combined) → Open PR. `actions/setup-node@39370e3970…` SHA-pinned per SH-001.
- **Acceptance** — `test/acceptance/test_HC_008_shepherd_poc.sh` grows from 23 to 28 assertions: adds `regen-lockfile.sh` to the executable-scripts check, asserts the hybrid-flow step names are in the workflow, and tracks the agent prompt's new wording ("manifest files only" replaces "dependencies and lockfiles").

Real proof of this flow: the ham-radio-compass run produced [PR #10](https://github.com/bboortz/ham-radio-compass/pull/10) (CRITICAL CVE-2025-7783 in `form-data`, fixed via `package.json` overrides + regenerated lockfile) — shepherd's first automated PR.

## [v0.2.1] — 2026-11-21

### Fixed

- `scripts/shepherd-poc/install-trivy.sh`: the sigstore verification was failing in CI with "bundle does not contain cert for verification". Trivy's `.sigstore.json` is the new sigstore bundle format (v0.3), which `cosign verify-blob` only parses when `--new-bundle-format` is passed. Added the flag and bumped the fallback cosign installer to v2.5.3. Observed live on GitHub Actions run 44900561346 after the HC-008 merge.

## [v0.2.0] — 2026-11-21

### Added (HC-008) — Shepherd Release 0 POC

- `.github/workflows/shepherd-poc.yml` runs on cron (05:00 UTC) and `workflow_dispatch`. Four-step pipeline: Trivy fs scan → Claude agent call → diff validation → PR open.
- `scripts/shepherd-poc/install-trivy.sh` installs Trivy v0.69.3 by downloading the official release and verifying the sigstore bundle (`cosign verify-blob`). No `aquasecurity/trivy-action` wrapper — CVE-2026-33634 proved that class of attack is live.
- `scripts/shepherd-poc/agent-call.sh` calls the Anthropic Messages API with the findings JSON. Hard-coded R0 defaults: `max_tokens=4096` (approximates the €1/run cap), 3 retries with exponential backoff. Prompt binds the agent to scope level 1 (deps + lockfiles only) and to the protected-files blocklist.
- `scripts/shepherd-poc/validate.sh` gates the candidate diff against the protected-files blocklist (`.github/workflows/**`, `.shepherd.yml`, `scripts/release.sh`, `VERSION`, `*.env`, `*.pem`, `*.key`) and a 50-line size cap. Exits 2 on violation. Only line of defence in R0 — R1 adds a sandbox perimeter.
- `scripts/shepherd-poc/open-pr.sh` applies the validated diff on a new branch and opens a PR against `dev` with labels `shepherd-poc` and `needs-review`.
- `test/acceptance/test_HC_008_shepherd_poc.sh` — 23 assertions, no network. Covers workflow shape, no-trivy-action-wrapper, SHA-pin invariant, validator behaviour across 4 diff fixtures, prompt wording, and the `no GITHUB_TOKEN in agent step` sandbox check.
- `test/acceptance/fixtures/HC_008_*.patch` — four unified-diff fixtures (blocked workflow, blocked `.shepherd.yml`, oversize, OK small).
- `docs/CAPABILITIES.md` — new `shepherd.*` section with 7 CAPs.

### Known gap

- R0's sandbox invariant ("no network except the model API", DESIGN §12) is **approximated, not enforced**. The agent step runs on a stock GitHub-hosted runner. The validator is the only enforcement line. R1 adds the network perimeter.

### Setup

- One new secret required on this repo: `ANTHROPIC_API_KEY` (`gh secret set ANTHROPIC_API_KEY -R bboortz/healthy`).

## [v0.1.0] — 2026-11-07

Initial tagged version. Bundles the repository bootstrap (HC-001) and the
CI + release workflow (HC-002).

### Added (HC-001)

- **DD-TGD workflow scaffold**: `docs/stories/` with `_template.md`,
  `_9-questions.md`, `INDEX.md`; `docs/plan/` with `_template.md` and
  `IDEAS.md`; `docs/CAPABILITIES.md` seeding 17 capabilities for existing
  `hc` behaviour.
- **Traceability gate**: `scripts/verify-traceability.sh` enforces
  bidirectional story ↔ plan ↔ test ↔ CAP links; `make verify-traceability`.
- **Memory scaffold**: `memory/MEMORY.md` + topic files (`project`,
  `code-quality`, `workflow`, `testing`, `zig-pitfalls`), each ≤ 150 lines.
- **Flowflow `Makefile`**: `tools`, `build`, `cross`, `test`,
  `test-acceptance`, `lint`, `verify-traceability`, `size`, `check`,
  `install-hooks`, `clean`, `distclean`.
- **One-shot bootstrap**: `make tools` installs Zig 0.17.1 via pipx
  (symlinks `python-zig` to `~/.local/bin/zig`), verifies Arch system
  packages; `SUDO=1` opts into `sudo pacman -S --needed`.
- **Pre-commit framework config** (`.pre-commit-config.yaml`): shellcheck,
  `zig fmt`, memory-size cap, `verify-traceability`.
- **Conventional-commit gate**: `.githooks/commit-msg` (later moved in
  HC-002).
- **Repo layout**: build outputs land under `bin/`; shell build driver
  lives at `scripts/build.sh` with `repo="$(cd "$here/.." && pwd)"`
  internal path resolution.
- **Acceptance harness**: `test/acceptance/test_HC_001_dd-tgd-bootstrap.sh`
  (50 assertions across 7 Gherkin scenarios).

### Added (HC-002)

- **CI pipeline** (`.github/workflows/ci.yml`): stratified by branch —
  `fast-check` on feature branches, `full-check` on `dev` + PRs to `dev`,
  `release-check` on `main`. Docs-only diffs short-circuit the heavy tier.
  Optional Telegram failure ping.
- **Release workflow** (`.github/workflows/release.yml`): manual
  `workflow_dispatch` fast-forwards `main` from `dev`, asserts CI green,
  tags `v<VERSION>`.
- **VERSION / CHANGELOG discipline**: `VERSION` file at the repo root;
  `scripts/verify-version-bumped.sh` enforces monotonic bump vs
  `origin/main`; `scripts/verify-changelog.sh` enforces a `## [v<VERSION>]`
  heading in this file. `make verify-version-bumped` + `make
  verify-changelog`.
- **Pre-push as the primary gate**: `.pre-commit-config.yaml` pre-push
  stage runs `make check` + `verify-version-bumped` + `verify-changelog`.
- **Hook install fix**: `make install-hooks` now defensively unsets
  `core.hooksPath` and installs commit-msg / pre-commit / pre-push via the
  `pre-commit` framework. Resolves the HC-001 conflict reported by the
  operator on 2026-11-07.
- **Branch model**: `main` is CI-promoted-only; `dev` is the integration
  branch. Documented in `memory/workflow.md` and `CLAUDE.md`.

### Moved

- `.githooks/commit-msg` → `scripts/check-commit-msg.sh`
  (consumed by pre-commit's `commit-msg` stage).

### Removed

- `.githooks/` directory (replaced by pre-commit framework managing
  `.git/hooks/` directly).

### Fixed (HC-002)

- **CI — Zig install on cold runners**: resolve `python-zig`'s install path
  via `pipx environment --value PIPX_BIN_DIR` and `mkdir -p ~/.local/bin`
  before the symlink. Previous recipe hard-coded `~/.local/bin/python-zig`
  which doesn't exist until pipx creates it on a specific runner.
- **`release.yml` — `checks: read` permission**: the "Assert CI is green"
  step calls `gh api repos/.../check-runs`, which the default
  `GITHUB_TOKEN` cannot access without an explicit `checks: read` scope.
  The workflow previously declared only `contents: write` and failed with
  `403 "Resource not accessible by integration"` on the first attempt to
  promote `dev`. Now declares both. `v0.1.0`'s git tag stays on the
  bootstrap merge SHA (`ac9c2af`); this fix is a post-tag main-branch
  carry that folds into the next bumped VERSION.
- **Acceptance test `test_HC_002_…` — fork bomb**: the Scenario-4
  "force-fail" block contained a leftover `"$0"` placeholder that
  recursively re-executed the script. Dormant before HC-002 merged
  (origin/main had no `VERSION` to trigger the guard); once HC-002
  merged, the guard passed and both local pre-push and CI full-check
  hung forever. Line removed; the real assertion two lines below was
  the only intended check.

### Added (HC-003)

- **`workflow.release-check-filter`** — `release.yml`'s "Assert CI is
  green" step now picks the latest **non-skipped** `Full check (make
  check)` check-run via `scripts/latest-ci-status.jq`. Correctly resolves
  the mixed-topology case where the same SHA carries both a dev-push
  success and a later main-push skip. Previous inline jq grabbed the
  latest overall (the skip), masking the real success.
- **`workflow.release-check-testable`** — jq filter extracted to
  `scripts/latest-ci-status.jq` (single source of truth consumed by both
  `release.yml` and the acceptance test). Four fixture JSON payloads
  under `test/acceptance/fixtures/hc-003/` cover success-after-skip,
  failure-after-success, only-skipped, and empty topologies.

### Fixed (HC-003)

- **`test_HC_002` Scenario-4 on `main`** — the force-fail assertion
  assumed `verify-version-bumped` would fail when VERSION matches
  `origin/main`'s. True off-main; on-main the script correctly
  short-circuits with exit 0, making the assertion unsatisfiable. Guard
  added — on `main` the test only asserts the short-circuit itself.
  Surfaced during the HC-002 → `main` manual bootstrap promotion push.

### Fixed (post-HC-007)

- **OCI labels `revision` + `created` empty on published image** — the
  `ARG GIT_SHA` + `ARG BUILD_TIMESTAMP` declarations lived only in the
  `builder` stage. Docker's ARG scoping doesn't carry across stages, so
  the Stage 2 `LABEL ...revision="${GIT_SHA}"` + `...created=
  "${BUILD_TIMESTAMP}"` lines silently expanded to empty strings on the
  first HC-007 publish. Re-declared both ARGs inside the runtime stage;
  added a regression guard in `test_HC_007_build-from-source.sh` that
  builds with a sentinel GIT_SHA + BUILD_TIMESTAMP and asserts the
  inspect-returned label values match.

### Added (HC-007)

- **`image.builds-from-source`** — top-level `Dockerfile` becomes
  multi-stage: stage 1 compiles `hc.zig` with Zig 0.17.1 inside
  `ghcr.io/bboortz/forge-builder-zig-trixie` (forge FG-072 — Zig +
  CA bundle + syft + git/curl/jq, apt-upgraded trixie userland); stage
  2 is `FROM scratch` + `COPY --from=builder /hc /hc`. `docker build .`
  from a fresh clone produces the image — no pre-built binary in the
  build context. Build-arg `ZIG_TARGET` (default `x86_64-linux`,
  CI overrides for arm64) replaces HC-005's `ARG HC_BIN`.
  Pre-flight verified on amd64 (404,608 B binary, runs clean against
  `benni.tech`) and aarch64 (346,752 B, `file(1)` confirms
  `ELF 64-bit LSB executable, ARM aarch64`).
- **`workflow.publish-ghcr-image` (extended)** —
  `.github/workflows/release.yml`'s `publish-image` job drops the two
  runner-side build-prep steps (`Install Zig 0.17.1 via pipx` and
  `Build amd64 + arm64 binaries via scripts/build.sh`); the Zig
  toolchain + source compile happen inside the Dockerfile's builder
  stage via `docker buildx build`. The two `buildx build` steps now
  pass `--build-arg ZIG_TARGET=<target>` and forward `GIT_SHA` +
  `BUILD_TIMESTAMP` into OCI image labels.
- **`.dockerignore`** (new) — allowlist shape: `*` then `!hc.zig`,
  `!scripts/build.sh`. Build-context minimalism; forces reviewer
  visibility on any new file joining the build context.
- **HC-005's acceptance test updated** — `ARG HC_BIN` / `COPY ${HC_BIN}`
  / `pipx install ziglang` / `scripts/build.sh` host-side invocation
  assertions swapped for `ARG ZIG_TARGET` + `COPY --from=builder /hc`
  + `--build-arg ZIG_TARGET=` + absence of removed step names in
  `publish-image`. Runtime-stage "no shell/USER/WORKDIR" assertions
  scoped to the slice after the final `FROM scratch` (via `awk`
  range) so the builder stage's legitimate `RUN`/`WORKDIR` don't
  false-trigger.

### Added (HC-006)

- **`hc.idle-mode`** — new subcommand `hc idle` blocks on `{SIGTERM,
  SIGINT}` via `sigprocmask(BLOCK) + signalfd + read`, then exits 0 on
  either signal. Zero CPU while blocked (process is in `TASK_INTERRUPTIBLE`;
  verified with `ps` showing `STAT=SN %CPU=0.0`). PID-1 safe: the
  signalfd pattern counts as explicit signal handling from the kernel's
  POV, so a scratch container with `CMD ["/hc", "idle"]` responds to
  `docker stop` within the grace window (measured <2s on a local
  round-trip test). `hc idle <anything>` exits 2 (usage error). Enables
  forge's FG-031 to collapse `healthy-scratch-trixie` to pure
  `FROM scratch + COPY /hc + CMD ["/hc", "idle"]` — no `sleep`, no libc,
  no OS packages. Binary cost: +216 bytes.
- **Invariant update** — `memory/project.md` now names `hc idle` as the
  **only** long-running shape and explicitly closes the door on a `hc
  watch` / `hc serve` / `--daemon` scope creep via a new "No daemon mode
  with side effects" line in the "What is NOT in scope" list.

### Added (HC-005)

- **`image.scratch-single-file`** — a new top-level `Dockerfile` packages
  the `hc` binary in a `FROM scratch` image. Build-arg `HC_BIN` selects
  which cross-compiled binary to COPY in; the resulting layer contains
  exactly one regular file (`/hc`) with `ENTRYPOINT ["/hc"]`. No shell,
  no `/etc/passwd`, no CA bundle, no implicit metadata. Locally verified
  with `docker export | tar -t` filtered for Docker's runtime overlay.
- **`workflow.publish-ghcr-image`** — `release.yml` grows a
  `publish-image` job that runs after the existing `promote` step. The job
  builds `hc` for `linux/amd64` + `linux/arm64` via the existing
  `scripts/build.sh` cross-targets, logs into `ghcr.io` with the default
  `GITHUB_TOKEN` (`packages: write`), pushes per-arch single-platform
  images, and creates a multi-arch manifest list under `:<version>`,
  `:<major>.<minor>`, `:<major>`, and `:latest`. Unblocks downstream
  consumers (e.g. `bboortz/forge`'s FG-030) to `COPY --from=ghcr.io/
  bboortz/hc:<ver> /hc /hc` in their own scratch Dockerfiles — no closure,
  no shell, 404 KB instead of GnuTLS's ~24 MB.

### Added (HC-004)

- **`docs.integration-patterns`** — `README.md` now carries a dedicated
  "Usage patterns" section with concrete, copy-paste-ready blocks for
  Docker (Dockerfile `HEALTHCHECK` + `docker-compose.yml`), Kubernetes
  (`startupProbe` + `readinessProbe` + `livenessProbe`, exec-form), and
  Ansible (`command`-module smoke task mirroring homelab's retry
  convention). Each environment covers the startup-tight (`-t 1`) and
  steady-state (`-t 5`) variants. A migration table maps the four common
  legacy patterns (`urllib.request.urlopen`, `curl -sf`, `wget -qO-`,
  `nc -z`) to their `hc` equivalents, drawn from the `bboortz/homelab`
  survey conducted 2026-11-08. Grep-based acceptance assertions prevent
  silent rot.
