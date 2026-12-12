#!/usr/bin/env bash
#
# Run the same checks as CI (.github/workflows/formula.yml) on your machine.
#
#     ./scripts/check.sh              # style, audit, checksums, install + smoke test
#     ./scripts/check.sh --quick      # skip install + smoke test (no changes to your system)
#     ./scripts/check.sh --link       # first point the keenableai/tap tap at this checkout
#
# Homebrew reads formulae from its own copy of the tap, at
# $(brew --repo keenableai/tap), not from wherever you cloned this repo. So
# that what you test is what you are editing, this script insists that the tap
# IS this checkout; `--link` makes it so with a symlink (which is also what
# CI's .github/actions/setup-tap does). Undo with: brew untap keenableai/tap && brew tap keenableai/tap

set -euo pipefail

TAP="keenableai/tap"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
QUICK=0
LINK=0
for arg in "$@"; do
  case "$arg" in
    --quick) QUICK=1 ;;
    --link)  LINK=1 ;;
    -h|--help) sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown option: $arg (try --help)" >&2; exit 2 ;;
  esac
done

command -v brew >/dev/null || { echo "Homebrew is not installed: https://brew.sh" >&2; exit 2; }

export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 HOMEBREW_NO_ENV_HINTS=1

# --- make sure Homebrew is reading THIS checkout ----------------------------
tap_dir="$(brew --repo "$TAP")"
current="$(cd "$tap_dir" 2>/dev/null && pwd -P || true)"
if [ "$current" != "$ROOT" ]; then
  if [ "$LINK" -eq 1 ]; then
    echo "==> Linking $TAP to $ROOT"
    if [ -e "$tap_dir" ] || [ -L "$tap_dir" ]; then
      brew untap "$TAP" >/dev/null 2>&1 || rm -f "$tap_dir"
    fi
    mkdir -p "$(dirname "$tap_dir")"
    ln -s "$ROOT" "$tap_dir"
  else
    cat >&2 <<EOF
Homebrew's $TAP tap is not this checkout, so brew would test other files.
  tap:      ${current:-<not tapped>}
  checkout: $ROOT
Re-run with --link to point the tap here, or work inside the tap itself:
  cd "$tap_dir"
EOF
    exit 2
  fi
fi

formulae=()
for f in "$ROOT"/Formula/*.rb; do
  formulae+=("$(basename "$f" .rb)")
done
[ "${#formulae[@]}" -gt 0 ] || { echo "no formulae in $ROOT/Formula" >&2; exit 2; }

step() { printf '\n\033[1m==> %s\033[0m\n' "$*"; }

step "brew style $TAP"
brew style "$TAP"

step "brew audit --tap $TAP"
brew audit --tap "$TAP"

for name in "${formulae[@]}"; do
  step "Checksums of every platform's archive: $name"
  # Downloads the archive for every OS/CPU the formula lists and verifies each
  # sha256, so a bad checksum for a machine you don't own still fails here.
  brew fetch --force --os all --arch all "$TAP/$name"
done

if [ "$QUICK" -eq 1 ]; then
  printf '\nAll quick checks passed (install skipped).\n'
  exit 0
fi

for name in "${formulae[@]}"; do
  step "Install and smoke-test: $name"
  if brew list --formula "$name" >/dev/null 2>&1; then
    brew reinstall "$TAP/$name"
  else
    brew install "$TAP/$name"
  fi
  "$ROOT/scripts/smoke-test.sh" "$name"
done

printf '\nAll checks passed.\n'
