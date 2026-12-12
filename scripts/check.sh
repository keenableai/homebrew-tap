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
# CI's .github/actions/setup-tap does). If the tap was a real clone, --link
# moves it aside (never deletes it) and prints the command that puts it back.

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
    if [ -L "$tap_dir" ]; then
      # An earlier --link (or another clone's): only the link goes.
      rm "$tap_dir"
    elif [ -e "$tap_dir" ]; then
      # A real clone may hold unpushed commits or untracked files, so it is
      # moved, not untapped: `brew untap` would delete it.
      # Outside Library/Taps: Homebrew treats every directory there as a tap,
      # so a backup inside it would be listed, loaded and updated as one.
      backup_root="${XDG_STATE_HOME:-$HOME/.local/state}/keenableai-homebrew-tap"
      backup="$backup_root/backup-$(date +%Y%m%d-%H%M%S)"
      mkdir -p "$backup_root"
      mv "$tap_dir" "$backup"
      echo "    Moved the existing tap to $backup"
      echo "    To put it back: rm \"$tap_dir\" && mv \"$backup\" \"$tap_dir\""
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
  [ -f "$f" ] || continue # an unmatched glob stays literal
  formulae+=("$(basename "$f" .rb)")
done
[ "${#formulae[@]}" -gt 0 ] || { echo "no formulae in $ROOT/Formula" >&2; exit 2; }

step() { printf '\n\033[1m==> %s\033[0m\n' "$*"; }

# Offenses in the code `dist` generates. They cannot be fixed in this
# repository (the next release would regenerate them), so they are skipped
# here and listed as upstream follow-ups in README.md:
#   FormulaAudit/Test         dist writes no `test do`; scripts/smoke-test.sh stands in
#   FormulaAudit/Desc         `desc` comes from the crate's description in Cargo.toml
#   Homebrew/SingleUseMethod  dist's helper methods (target_triple, install_binary_aliases!)
# and one audit (not a cop):
#   version                   dist writes `version "X"` although the URL carries it
# Every other style or audit problem fails the check.
DIST_COPS="FormulaAudit/Test,FormulaAudit/Desc,Homebrew/SingleUseMethod"
DIST_AUDITS="version"

# Homebrew 6+ only loads formulae from non-official taps that are trusted.
# Trust just the formulae under test, not the whole tap.
if brew trust --help >/dev/null 2>&1; then
  for name in "${formulae[@]}"; do
    brew trust --formula "$TAP/$name" >/dev/null
  done
fi

# Style the formulae only: pointed at the whole tap, `brew style` also
# reformats shell scripts to Homebrew's own conventions, including
# scripts/gitleaks-selftest.sh, which must stay a verbatim copy of the shared one.
step "brew style (formulae)"
brew style --except-cops "$DIST_COPS" "$ROOT"/Formula/*.rb

for name in "${formulae[@]}"; do
  step "brew audit: $name"
  brew audit --except-cops "$DIST_COPS" --except "$DIST_AUDITS" "$TAP/$name"
done

step "Self-test of the checksum verifier"
"$ROOT/scripts/test-verify-checksums.sh"

for name in "${formulae[@]}"; do
  step "Checksums of every platform's archive: $name"
  # Not `brew fetch --os all --arch all`: dist selects URLs with `OS.mac?` and
  # `Hardware::CPU.arm?`, which read the real host, so every simulated
  # platform would fetch this machine's archive again.
  "$ROOT/scripts/verify-checksums.sh" "$ROOT/Formula/$name.rb"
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
