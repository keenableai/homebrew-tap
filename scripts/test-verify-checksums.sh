#!/usr/bin/env bash
#
# Offline regression test for scripts/verify-checksums.sh: every formula
# layout it cannot fully read must fail BEFORE anything is downloaded, so a
# platform's archive can never be skipped silently.
#
#     ./scripts/test-verify-checksums.sh

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

SUM="$(printf '%064d' 0)"
U="https://example.invalid/a.tar.gz"
failed=0

# must_reject <name> <formula body>: the script must exit non-zero, and must
# not reach the download step (example.invalid never resolves, so a download
# attempt would print "download failed").
must_reject() {
  local name="$1" body="$2" out
  printf '%s\n' "$body" >"$TMP/$name.rb"
  if out="$("$ROOT/scripts/verify-checksums.sh" "$TMP/$name.rb" 2>&1)"; then
    printf '  \033[31mFAIL\033[0m  %s: accepted\n' "$name"
    failed=1
  elif grep -q 'download failed' <<<"$out"; then
    printf '  \033[31mFAIL\033[0m  %s: tried to download before rejecting\n' "$name"
    failed=1
  else
    printf '  \033[32mok\033[0m    %s rejected\n' "$name"
  fi
}

must_reject mixed-parens-url "  url \"$U\"
  sha256 \"$SUM\"
  url(\"$U\")
  sha256(\"$SUM\")"
must_reject single-quoted "  url \"$U\"
  sha256 \"$SUM\"
  url '$U'
  sha256 '$SUM'"
must_reject split-pair "  url \"$U\"
  # a comment in between
  sha256 \"$SUM\""
must_reject url-without-sha "  url \"$U\"
  sha256 \"$SUM\"
  url \"$U\""
must_reject sha-without-url "  sha256 \"$SUM\""
must_reject short-sha "  url \"$U\"
  sha256 \"abc123\""
must_reject url-with-trailing-option "  url \"$U\", using: :nounzip
  sha256 \"$SUM\""
must_reject no-pairs "class Foo < Formula
end"

echo
if [ "$failed" -ne 0 ]; then
  echo "verify-checksums self-test FAILED"
  exit 1
fi
echo "verify-checksums self-test passed"
