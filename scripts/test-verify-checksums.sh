#!/usr/bin/env bash
#
# Offline regression test for scripts/verify-checksums.sh.
#
#     ./scripts/test-verify-checksums.sh
#
# Every formula layout the verifier cannot fully read must fail with a layout
# error BEFORE anything is downloaded, so no platform's archive can be skipped
# silently. A stub `curl`, first on PATH, records each call and serves known
# bytes, so the test needs no network and can tell "rejected the layout" from
# "downloaded and then failed". A valid fixture is the positive control.

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# --- stub curl: logs its URL argument, writes fixed bytes to -o <file> -------
mkdir -p "$TMP/bin"
cat >"$TMP/bin/curl" <<'STUB'
#!/usr/bin/env bash
out=""
url=""
while [ $# -gt 0 ]; do
  case "$1" in
    -o) out="$2"; shift 2 ;;
    https://*|http://*) url="$1"; shift ;;
    *) shift ;;
  esac
done
printf '%s\n' "$url" >>"$CURL_LOG"
printf 'fixture archive bytes\n' >"$out"
STUB
chmod +x "$TMP/bin/curl"
export CURL_LOG="$TMP/curl.log"

if command -v sha256sum >/dev/null; then
  GOOD="$(printf 'fixture archive bytes\n' | sha256sum | cut -d' ' -f1)"
else
  GOOD="$(printf 'fixture archive bytes\n' | shasum -a 256 | cut -d' ' -f1)"
fi
BAD="$(printf '%064d' 0)"
U1="https://example.invalid/a.tar.gz"
U2="https://example.invalid/b.tar.gz"
failed=0

# run <name> <body>: runs the verifier on <body> with the stub curl; sets
# $status, $out and $calls (number of downloads attempted).
run() {
  printf '%s\n' "$2" >"$TMP/$1.rb"
  : >"$CURL_LOG"
  out="$(PATH="$TMP/bin:$PATH" "$ROOT/scripts/verify-checksums.sh" "$TMP/$1.rb" 2>&1)"
  status=$?
  calls="$(wc -l <"$CURL_LOG" | tr -d ' ')"
}
ok() { printf '  \033[32mok\033[0m    %s\n' "$*"; }
bad() {
  printf '  \033[31mFAIL\033[0m  %s\n' "$*"
  failed=1
}

# must_reject <name> <body>: a layout error, and not a single download.
must_reject() {
  run "$1" "$2"
  if [ "$status" -eq 0 ]; then
    bad "$1: accepted"
  elif [ "$calls" -ne 0 ]; then
    bad "$1: downloaded $calls archive(s) before failing"
  elif ! grep -qE 'every url needs|no url/sha256 pairs' <<<"$out"; then
    bad "$1: failed, but not with a layout error: $out"
  else
    ok "$1 rejected before any download"
  fi
}

# --- positive controls --------------------------------------------------------
run valid "  url \"$U1\"
  sha256 \"$GOOD\"

  url \"$U2\"
  sha256 \"$GOOD\""
if [ "$status" -eq 0 ] && [ "$calls" -eq 2 ]; then
  ok "valid layout: both archives downloaded and verified"
else
  bad "valid layout: exit $status after $calls download(s): $out"
fi

run mismatch "  url \"$U1\"
  sha256 \"$BAD\""
if [ "$status" -ne 0 ] && [ "$calls" -eq 1 ] && grep -q 'actual' <<<"$out"; then
  ok "wrong checksum: downloaded, then failed on the digest"
else
  bad "wrong checksum: exit $status after $calls download(s): $out"
fi

# --- layouts that must be rejected up front -----------------------------------
must_reject mixed-parens-url "  url \"$U1\"
  sha256 \"$GOOD\"
  url(\"$U2\")
  sha256(\"$GOOD\")"
must_reject single-quoted "  url \"$U1\"
  sha256 \"$GOOD\"
  url '$U2'
  sha256 '$GOOD'"
must_reject split-pair "  url \"$U1\"
  # a comment in between
  sha256 \"$GOOD\""
must_reject url-without-sha "  url \"$U1\"
  sha256 \"$GOOD\"
  url \"$U2\""
must_reject sha-without-url "  sha256 \"$GOOD\""
must_reject short-sha "  url \"$U1\"
  sha256 \"abc123\""
must_reject url-with-trailing-option "  url \"$U1\", using: :nounzip
  sha256 \"$GOOD\""
must_reject no-pairs "class Foo < Formula
end"

echo
if [ "$failed" -ne 0 ]; then
  echo "verify-checksums self-test FAILED"
  exit 1
fi
echo "verify-checksums self-test passed"
