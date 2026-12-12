#!/usr/bin/env bash
#
# Download every archive a formula lists and check it against its sha256.
#
#     ./scripts/verify-checksums.sh Formula/keenable-cli.rb
#
# Covers all platforms from any one machine. `brew fetch --os all --arch all`
# cannot do that for dist's formulae: they choose the URL with `OS.mac?` and
# `Hardware::CPU.arm?`, which read the real host, not the simulated platform.
#
# Each `url "..."` must have its `sha256 "..."` on the next non-blank line
# (dist's layout), so a checksum can never be matched to another platform's
# archive. Any url or sha256 line in another form fails the check instead of
# being skipped, so no archive goes unchecked. Tested by
# scripts/test-verify-checksums.sh.

set -euo pipefail

file="${1:?usage: $0 Formula/<name>.rb}"
[ -f "$file" ] || { echo "no such formula: $file" >&2; exit 2; }

if command -v sha256sum >/dev/null; then
  sha256() { sha256sum "$1" | cut -d' ' -f1; }
else
  sha256() { shasum -a 256 "$1" | cut -d' ' -f1; }
fi

# One "URL SHA256" line per url; "UNPAIRED <line>" where the layout breaks.
pairs="$(awk '
  /^[[:space:]]*$/ { next }
  {
    if (match($0, /^[[:space:]]*url "[^"]+"[[:space:]]*$/)) {
      if (url != "") print "UNPAIRED " url
      url = $0; sub(/^[[:space:]]*url "/, "", url); sub(/".*/, "", url)
      next
    }
    if (match($0, /^[[:space:]]*sha256 "[0-9a-f]+"[[:space:]]*$/)) {
      sum = $0; sub(/^[[:space:]]*sha256 "/, "", sum); sub(/".*/, "", sum)
      if (length(sum) != 64) print "UNPAIRED sha256 " sum " (not 64 hex digits)"
      else if (url == "") print "UNPAIRED sha256 " sum
      else print url " " sum
      url = ""
      next
    }
    # Any other url/sha256 declaration (url(...), single quotes, a mirror,
    # an inline comment) is a layout this parser does not read. Fail rather
    # than skip it, or that archive would go unchecked.
    if (match($0, /^[[:space:]]*(url|sha256)([[:space:](]|$)/)) {
      print "UNPAIRED unsupported layout: " $0
      url = ""
      next
    }
    if (url != "") { print "UNPAIRED " url; url = "" }
  }
  END { if (url != "") print "UNPAIRED " url }
' "$file")"

if grep -q '^UNPAIRED' <<<"$pairs"; then
  echo "$file: every url needs its sha256 on the next line:" >&2
  grep '^UNPAIRED' <<<"$pairs" | sed 's/^UNPAIRED /  /' >&2
  exit 1
fi
[ -n "$pairs" ] || { echo "$file: no url/sha256 pairs found" >&2; exit 1; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

failed=0
while read -r url want; do
  if ! curl --proto '=https' --proto-redir '=https' --tlsv1.2 -fsSL --retry 3 \
    -o "$tmp/archive" "$url"; then
    printf '  \033[31mFAIL\033[0m  download failed: %s\n' "$url"
    failed=1
    continue
  fi
  got="$(sha256 "$tmp/archive")"
  if [ "$got" = "$want" ]; then
    printf '  \033[32mok\033[0m    %s\n' "${url##*/}"
  else
    printf '  \033[31mFAIL\033[0m  %s\n        formula %s\n        actual  %s\n' "$url" "$want" "$got"
    failed=1
  fi
done <<<"$pairs"

exit "$failed"
