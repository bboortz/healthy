#!/bin/sh
# test_HC_007_build-from-source.sh — Dockerfile builds hc.zig from source
# inside the image (forge FG-072 builder) instead of packaging a pre-built
# binary via ARG HC_BIN.
# Story: docs/stories/HC-007-build-from-source.md
# Plan:  docs/plan/HC-007-build-from-source-plan.md
# CAPs:  image.builds-from-source
# Extends: workflow.publish-ghcr-image

set -u
pass=0; fail=0

here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
cd "$repo" || exit 1

assert_rc() { want=$1; shift; "$@" >/dev/null 2>&1; rc=$?
  if [ "$rc" = "$want" ]; then pass=$((pass + 1))
  else fail=$((fail + 1)); echo "FAIL want=$want got=$rc: $*"; fi; }

assert_grep() { pat=$1; file=$2
  if grep -Eq "$pat" "$file" 2>/dev/null; then pass=$((pass + 1))
  else fail=$((fail + 1)); echo "FAIL grep '$pat' in $file"; fi; }

assert_absent_in_file() { pat=$1; file=$2
  if grep -Eq "$pat" "$file" 2>/dev/null; then
    fail=$((fail + 1)); echo "FAIL $file should NOT contain '$pat'"
  else pass=$((pass + 1)); fi; }

# release.yml slice-grep (same awk-range technique HC-005 uses).
in_release_section() {
  pat=$1; start=$2; stop=$3
  awk -v s="$start" -v e="$stop" '
    $0 ~ s { inside=1; next }
    inside && $0 ~ e { exit }
    inside { print }
  ' .github/workflows/ci-release.yml | grep -Eq "$pat" 2>/dev/null
}
assert_in_publish() { pat=$1; label=$2
  if in_release_section "$pat" '^  publish-image:' '^  [a-z_]+:'; then pass=$((pass + 1))
  else fail=$((fail + 1)); echo "FAIL (in publish-image: $label) grep '$pat'"; fi; }
assert_absent_in_publish() { pat=$1; label=$2
  if in_release_section "$pat" '^  publish-image:' '^  [a-z_]+:'; then
    fail=$((fail + 1)); echo "FAIL (publish-image should NOT contain $label) grep '$pat'"
  else pass=$((pass + 1)); fi; }

# ----- Scenario 1 — multi-stage Dockerfile (builder + scratch runtime) -----
# Exactly two FROM instructions.
from_count=$(grep -cE '^FROM' Dockerfile 2>/dev/null)
if [ "$from_count" = "2" ]; then pass=$((pass + 1))
else fail=$((fail + 1)); echo "FAIL expected 2 FROM instructions, got $from_count"; fi
# First FROM references the forge Zig builder; second is scratch.
assert_grep '^FROM --platform=linux/amd64 \$\{?FORGE_BUILDER_ZIG_REF' Dockerfile
assert_grep '^FROM scratch\s*$'                                       Dockerfile
# No ARG HC_BIN anywhere (clean break from HC-005's contract).
assert_absent_in_file '^ARG HC_BIN'            Dockerfile
assert_absent_in_file 'build-arg HC_BIN'       Dockerfile
# New build-arg is ZIG_TARGET with a semver-ish default.
assert_grep '^ARG ZIG_TARGET='                 Dockerfile
# COPY from the builder stage lands at /hc.
assert_grep '^COPY --from=builder /hc /hc\s*$' Dockerfile

# ----- Scenario 2 — builder uses forge's Zig; healthy owns no toolchain ----
# Reference to the forge builder image is explicit.
assert_grep 'ghcr.io/bboortz/forge-builder-zig-trixie' Dockerfile
# The healthy Dockerfile must NOT install Zig or any apt package itself —
# the forge base owns the toolchain. Both anti-patterns would reintroduce
# the state HC-007 is trying to delete.
assert_absent_in_file 'pipx install'    Dockerfile
assert_absent_in_file '^RUN apt-get'    Dockerfile
assert_absent_in_file 'ziglang=='       Dockerfile
# The RUN that builds hc passes TARGET=${ZIG_TARGET} so build.sh's env
# picks it up (the bug we caught in pre-flight).
assert_grep '^RUN TARGET=\$\{ZIG_TARGET\}' Dockerfile

# ----- Scenario 3 — docker build from a fresh checkout works end-to-end ---
# Docker-availability-gated (same shape as HC-005's online block).
if command -v docker >/dev/null 2>&1; then
  tag=hc-test-hc007:local
  if docker build --quiet --build-arg ZIG_TARGET=x86_64-linux -t "$tag" . >/dev/null 2>&1; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1)); echo "FAIL docker build from source failed"
  fi

  # Runtime behavior: the image's hc completes a verified HTTPS probe. The
  # target is a throwaway TLS 1.3 server on this host, reached with
  # --network host (Linux only). It used to be https://api.github.com/, which
  # failed CI at random with a non-2xx status (issue #58, and dev at 2bf7457).
  work=$(mktemp -d); srv_pid=""
  trap '[ -n "$srv_pid" ] && kill "$srv_pid" 2>/dev/null; rm -rf "$work"' EXIT
  for ca in ca wrong-ca; do
    openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes \
      -keyout "$work/$ca.key" -out "$work/$ca.pem" -sha256 -days 3 \
      -subj "/CN=hc007-$ca" >/dev/null 2>&1
  done
  openssl req -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes \
    -keyout "$work/srv.key" -out "$work/srv.csr" -subj "/CN=app.test" >/dev/null 2>&1
  printf 'subjectAltName=DNS:app.test\nbasicConstraints=CA:FALSE\n' > "$work/ext.cnf"
  openssl x509 -req -in "$work/srv.csr" -CA "$work/ca.pem" -CAkey "$work/ca.key" \
    -CAcreateserial -days 3 -sha256 -extfile "$work/ext.cnf" \
    -out "$work/srv.pem" >/dev/null 2>&1

  # Port 0: the kernel picks a free port, so nothing can collide with it.
  python3 - "$work" 2>"$work/srv.err" <<'PY' &
import http.server, os, ssl, sys
work = sys.argv[1]

class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def do_GET(self):
        self.send_response(200 if self.path == "/health" else 503)
        self.end_headers()
        self.wfile.write(b"ok")

class Server(http.server.ThreadingHTTPServer):
    def handle_error(self, request, client_address):
        pass  # the wrong-CA case aborts its handshake on purpose

s = Server(("127.0.0.1", 0), H)
c = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
c.minimum_version = ssl.TLSVersion.TLSv1_3
c.load_cert_chain(f"{work}/srv.pem", f"{work}/srv.key")
s.socket = c.wrap_socket(s.socket, server_side=True)
with open(f"{work}/port.tmp", "w") as f:
    f.write(str(s.server_address[1]))
os.rename(f"{work}/port.tmp", f"{work}/port")
s.serve_forever()
PY
  srv_pid=$!
  i=0; while [ ! -s "$work/port" ] && [ $i -lt 100 ]; do i=$((i + 1)); sleep 0.1; done

  # image_probe <want-rc> <want-output> <ca-file> <path> <label>
  # hc exits 1 for every failure, so the output proves it failed for this reason.
  image_probe() {
    out=$(docker run --rm --network host -v "$work/$3:/ca.pem:ro" "$tag" \
      --ca /ca.pem -H app.test "https://127.0.0.1:$port$4" 2>&1); rc=$?
    if [ "$rc" = "$1" ] && [ "$out" = "$2" ]; then pass=$((pass + 1))
    else fail=$((fail + 1)); echo "FAIL image probe ($5): want rc=$1 '$2', got rc=$rc: $out"; fi
  }
  if [ -s "$work/port" ]; then
    port=$(cat "$work/port")
    image_probe 0 "" ca.pem /health "healthy endpoint, right CA"
    image_probe 1 "hc: BadStatus" ca.pem /down "503 is unhealthy"
    image_probe 1 "hc: TlsCertificateNotVerified" wrong-ca.pem /health "wrong CA is rejected"
  else
    fail=$((fail + 1)); echo "FAIL local TLS server did not start: $(cat "$work/srv.err")"
  fi

  # Regression guard (post-HC-007 ship, 2026-11-20): OCI labels for
  # revision + created must populate from --build-arg values, not expand
  # to empty strings. Multi-stage Docker ARG scoping requires each stage
  # that USES an ARG to declare it; the runtime stage was missing the
  # re-declaration, so the LABEL lines silently expanded to "".
  docker build --quiet --build-arg ZIG_TARGET=x86_64-linux \
    --build-arg GIT_SHA=hc007-label-test \
    --build-arg BUILD_TIMESTAMP=2026-11-20T00:00:00Z \
    -t "${tag}-labels" . >/dev/null 2>&1
  rev=$(docker image inspect "${tag}-labels" --format '{{index .Config.Labels "org.opencontainers.image.revision"}}')
  crt=$(docker image inspect "${tag}-labels" --format '{{index .Config.Labels "org.opencontainers.image.created"}}')
  if [ "$rev" = "hc007-label-test" ] && [ "$crt" = "2026-11-20T00:00:00Z" ]; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    echo "FAIL runtime-stage ARG propagation: revision='$rev' created='$crt'"
  fi
  docker image rm "${tag}-labels" >/dev/null 2>&1 || true

  # Image shape invariant from HC-005 still holds: /hc is the only regular
  # file in the layer (filter Docker's runtime overlay).
  cid=$(docker create "$tag" 2>/dev/null)
  if [ -n "$cid" ]; then
    contents=$(docker export "$cid" 2>/dev/null \
      | tar -t \
      | grep -vE '^\.dockerenv$|^(dev|proc|sys|etc)(/|$)' \
      || true)
    docker rm "$cid" >/dev/null 2>&1
    if [ "$(printf '%s\n' "$contents" | wc -l)" = "1" ] && [ "$contents" = "hc" ]; then
      pass=$((pass + 1))
    else
      fail=$((fail + 1))
      echo "FAIL image layer should contain exactly /hc; got:"
      printf '  %s\n' "$contents"
    fi
  else
    fail=$((fail + 1)); echo "FAIL could not docker-create from $tag"
  fi

  docker image rm "$tag" >/dev/null 2>&1 || true
else
  echo "note: docker not available — skipping online build-from-source scenario"
fi

# ----- Scenario 4 — image size is in the right order of magnitude ---------
# Keep HC-005's ceiling (<500 KB) — the whole point is "the image stays tiny."
# The floor is intentionally loose (>50 KB catches "truncated / nothing in
# the layer") — the forge builder image's Zig stdlib build may produce
# smaller artefacts than a pipx-installed Zig on the host (observed CI
# 2026-11-20: 185 KB from forge base vs 404 KB from pipx), and that's a
# legitimately working hc. Scenario 3's `docker run ... exit 0` is the
# real functional check.
if command -v docker >/dev/null 2>&1; then
  tag=hc-test-hc007-size:local
  if docker build --quiet --build-arg ZIG_TARGET=x86_64-linux -t "$tag" . >/dev/null 2>&1; then
    sz=$(docker image inspect "$tag" --format '{{.Size}}' 2>/dev/null)
    if [ -n "$sz" ] && [ "$sz" -gt 50000 ] && [ "$sz" -lt 500000 ]; then
      pass=$((pass + 1))
    else
      fail=$((fail + 1)); echo "FAIL image size $sz bytes (want 50000 < sz < 500000)"
    fi
    docker image rm "$tag" >/dev/null 2>&1 || true
  else
    fail=$((fail + 1)); echo "FAIL docker build for size check failed"
  fi
fi

# ----- Scenario 5 — release.yml publish-image job slimmed -----------------
# Assert the actual step `- name:` lines, not raw substrings — the removed
# names appear in a surviving explanatory comment, so a bare grep would
# false-flag. [-] prevents grep -E from parsing leading hyphens as flags.
assert_absent_in_publish '- name: Install Zig 0\.17\.1 via pipx' "removed pipx install step"
assert_absent_in_publish 'scripts/build\.sh' "removed scripts/build.sh invocation"
assert_absent_in_publish '[-][-]build-arg HC_BIN='   "removed HC_BIN build-arg"
# Present build-args use ZIG_TARGET.
assert_in_publish '[-][-]build-arg ZIG_TARGET=x86_64-linux'  "amd64 ZIG_TARGET"
assert_in_publish '[-][-]build-arg ZIG_TARGET=aarch64-linux' "arm64 ZIG_TARGET"
# OCI label provenance passes through.
assert_in_publish '[-][-]build-arg GIT_SHA='        "GIT_SHA build-arg"
assert_in_publish '[-][-]build-arg BUILD_TIMESTAMP=' "BUILD_TIMESTAMP build-arg"

# ----- Scenario 6 — .dockerignore is tight (allowlist) --------------------
# The allowlist shape: `*` then `!<path>` for each file the Dockerfile
# COPIes. Protects against accidental growth of the build context.
assert_grep '^\*\s*$' .dockerignore
assert_grep '^!hc\.zig\s*$' .dockerignore
assert_grep '^!scripts/build\.sh\s*$' .dockerignore

echo "pass=$pass fail=$fail"
[ "$fail" = 0 ]
