# Keenable Homebrew tap

[![formula](https://github.com/keenableai/homebrew-tap/actions/workflows/formula.yml/badge.svg)](https://github.com/keenableai/homebrew-tap/actions/workflows/formula.yml)
[![keenable-cli](https://img.shields.io/github/v/release/keenableai/keenable-cli?label=keenable-cli)](https://github.com/keenableai/keenable-cli/releases/latest)

[Homebrew](https://brew.sh) formulae for [Keenable](https://keenable.ai), the web search engine built for AI agents.

| Formula | What it installs | Platforms |
|---|---|---|
| [`keenable-cli`](Formula/keenable-cli.rb) | The [`keenable`](https://github.com/keenableai/keenable-cli) command: web search, page fetch and monitors from your terminal, plus one-command MCP setup for Claude Code, Cursor, Codex and other agents | macOS and Linux (glibc), Apple Silicon/arm64 and Intel/x86_64 |

## Install

```bash
brew install keenableai/tap/keenable-cli
```

This taps the repository and installs the formula in one step. Naming the
formula in full also tells Homebrew to trust it: since
[Homebrew 6](https://docs.brew.sh/Tap-Trust), formulae from non-official taps
load only once trusted. To tap first and use the short name, trust the formula
yourself:

```bash
brew tap keenableai/tap
brew trust --formula keenableai/tap/keenable-cli
brew install keenable-cli
```

In a `Brewfile` (`brew bundle`), use the full name and declare the trust, so
a fresh machine needs no interactive setup:

```ruby
brew "keenableai/tap/keenable-cli", trusted: true
```

See [Homebrew's Brewfile docs](https://docs.brew.sh/Brew-Bundle-and-Brewfile#trusted).

Then try it. Search and fetch work without an account:

```bash
keenable search "rust async patterns" -p          # search the web
keenable fetch https://docs.keenable.ai/cli -p    # read a page as clean markdown
keenable configure-mcp --all                      # add Keenable to your AI coding agents
keenable login                                    # optional: higher rate limits
```

Full CLI reference: **[docs.keenable.ai/cli](https://docs.keenable.ai/cli)**,
or `keenable <command> --help`.

### Update and uninstall

```bash
brew update && brew upgrade keenable-cli
keenable update --check        # shows the newest version and how this copy was installed
```

```bash
brew uninstall keenable-cli
brew untap keenableai/tap      # optional
```

Uninstalling removes the binary only. Before you uninstall, run
`keenable reset --all` to take Keenable out of the MCP clients that
`configure-mcp` set up, and `keenable logout` to remove the saved key. Your
settings stay in `~/.keenable/` until you delete it.

### Shell completions

The formula installs the binary and man pages, but not shell completions.
The binary prints them for you; add one line to your shell's startup file:

```bash
source <(keenable completion zsh)       # ~/.zshrc, after compinit
eval "$(keenable completion bash)"      # ~/.bashrc
keenable completion fish | source       # ~/.config/fish/config.fish
```

Generating them at startup keeps them in step with the installed version
after every `brew upgrade`.

### Man pages

Every subcommand has a man page (`keenable.1`, `keenable-search.1`,
`keenable-monitors-create.1`, ...). Homebrew keeps them in the package's share
directory, outside the default `MANPATH`:

```bash
man -M "$(brew --prefix)/share/keenable-cli/man" keenable-search
```

To make plain `man keenable` work, add this to your shell's startup file:

```bash
export MANPATH="$(brew --prefix)/share/keenable-cli/man:$MANPATH"
```

### Not using Homebrew?

The [keenable-cli README](https://github.com/keenableai/keenable-cli#installation)
has a shell installer for macOS and Linux, a PowerShell installer for Windows,
and `cargo install`.

## Troubleshooting

**`No available formula with the name "keenableai/tap/keenable-cli"`** or an
old version after a release: your local copy of the tap is stale.

```bash
brew update
```

**`The following taps are not trusted: keenableai/tap`** (Homebrew 6 and
later): you used the short name `keenable-cli`, or ran a command that loads the
whole tap. Install by the full name, or trust the formula once:

```bash
brew trust --formula keenableai/tap/keenable-cli
```

**`keenable` runs a different version than Homebrew installed.** You probably
also have a copy from the shell installer (in `~/.cargo/bin`), and it comes
first on your `PATH`:

```bash
which -a keenable                  # every keenable on PATH, first one wins
keenable update --check            # "install_method" says which copy is running
```

Keep one: either remove `~/.cargo/bin/keenable`, or `brew uninstall keenable-cli`.

**Anything else** (login, network, MCP setup): `keenable doctor` checks the
whole setup and says what to fix. Still stuck? Open an issue on
[keenable-cli](https://github.com/keenableai/keenable-cli/issues/new/choose),
or write to support@keenable.ai. Problems with the formula itself (install
fails, wrong checksum, missing files) belong in
[this repository's issues](https://github.com/keenableai/homebrew-tap/issues).

---

## For maintainers

### How a release gets here

You do not edit formulae in this repository by hand. Each one is generated by
[`dist`](https://opensource.axo.dev/cargo-dist/) in its project's release
workflow, and lands here through a PR, because `main` only takes approved PRs.
For keenable-cli ([`RELEASE.md`](https://github.com/keenableai/keenable-cli/blob/main/RELEASE.md)
there has the whole procedure):

1. A maintainer runs `tools/release.sh` in
   [keenable-cli](https://github.com/keenableai/keenable-cli). It bumps the
   version through a PR, and merging that tags `vX.Y.Z`.
2. The tag starts the release workflow. It builds an archive per platform
   and dist writes `Formula/keenable-cli.rb` with the new version, URLs and
   SHA-256 checksums. After one approval in the `release` environment, it
   publishes the GitHub release and the formula.
3. Its `publish-homebrew-formula` job (hand-edited from dist's default) pushes
   the formula to a `keenable-cli-vX.Y.Z` branch here, with a deploy key that
   only the `release` environment can read. It never pushes to `main`.
4. `tools/release-tap-pr.sh` (run by `release.sh`) opens the PR
   `keenable-cli X.Y.Z` as that maintainer, checks that every URL and checksum
   matches the published release and that the PR changes only the formula,
   waits until the PR is mergeable, and squash-merges it.
5. The [`formula`](.github/workflows/formula.yml) workflow checks the PR in
   the meantime (see below). Users get the new version on their next
   `brew update`.

A hand edit to a generated formula is overwritten by the next release. To
change what the formula does (description, platforms, which files are
installed), change `dist-workspace.toml` in the project repository instead.

### Reviewing a release PR

The diff should change only the version, the four URLs, and the four
`sha256` lines. If anything else changed, a `dist` upgrade or config change
upstream caused it: check that it was meant. Then wait for the checks.

### Checks

| Workflow | Runs on | What it checks |
|---|---|---|
| [`formula`](.github/workflows/formula.yml) | PRs and pushes touching `Formula/` or `scripts/`, weekly, manual | `brew style` and `brew audit` on the formulae; [`scripts/verify-checksums.sh`](scripts/verify-checksums.sh) downloads **every** archive each formula lists (all OS/CPU combinations, from one runner) and checks its sha256; then on macOS arm64, macOS x86_64, Linux x86_64 and Linux arm64 runs `brew install` and [`scripts/smoke-test.sh`](scripts/smoke-test.sh) (on `PATH`, exact version, `--help`, plus each formula's declared completions and man pages) |
| [`secret-scan`](.github/workflows/secret-scan.yml) | PRs and pushes to `main`, weekly | [gitleaks](https://github.com/gitleaks/gitleaks) on the new commits (blocking) and full history (weekly report), with the shared Keenable policy in [`.gitleaks.toml`](.gitleaks.toml) |

The generated formulae have no `test do` block, so `brew test` has nothing
to run. `scripts/smoke-test.sh` is that test.

Style and audit skip the checks that only the generator can fix:
no `test do` block, a `desc` that is too long and starts with the product name
(it comes from the crate's description in `Cargo.toml`), dist's single-use
helper methods, and a `version` line the URL already implies. The list, with
the reason for each, is `DIST_COPS` and `DIST_AUDITS` in
[`scripts/check.sh`](scripts/check.sh). Every other offense fails CI.

The weekly `formula` run catches problems no PR would show: a release asset
deleted on GitHub, or a new Homebrew release that rejects the formula.

### Run the checks locally

```bash
git clone https://github.com/keenableai/homebrew-tap && cd homebrew-tap
./scripts/check.sh --link     # first time: point Homebrew's keenableai/tap at this clone
./scripts/check.sh            # style, audit, all checksums, install + smoke test
./scripts/check.sh --quick    # the same, without installing anything
```

Homebrew reads formulae from its own copy of the tap
(`$(brew --repo keenableai/tap)`), not from your clone. `--link` replaces that
copy with a symlink to your clone, so the checks test the files you are
editing. If the tap was a real clone, `--link` moves it to
`~/.local/state/keenableai-homebrew-tap/backup-<time>` rather than deleting
it, so unpushed work in it survives, and prints the command that puts it back.
The script also trusts each formula it tests (`brew trust --formula`), since
Homebrew 6+ won't load them otherwise. To go back to a normal tap from a link:

```bash
rm "$(brew --repo keenableai/tap)" && brew tap keenableai/tap
```

The checksum check needs no Homebrew at all, so it also works on its own:

```bash
./scripts/verify-checksums.sh Formula/keenable-cli.rb
```

To test a release PR before merging it:

```bash
git fetch origin pull/13/head:pr-13 && git checkout pr-13
./scripts/check.sh
```

### Secret scanning

[`.gitleaks.toml`](.gitleaks.toml) is the shared company policy; copy changes
from the canonical version rather than editing it here. After any change to
it, run the self-test, which plants fake secrets and checks that each is
caught or ignored as intended:

```bash
./scripts/gitleaks-selftest.sh    # needs gitleaks: brew install gitleaks
```

If the scan flags a commit, treat the secret as live and rotate it first;
the failing job prints what to do next.

### Adding a formula

A project publishes here the way keenable-cli does; copy its setup:

1. In the project's `dist-workspace.toml`, add `"homebrew"` to `installers`,
   and set `tap = "keenableai/homebrew-tap"` and
   `publish-jobs = ["homebrew"]`.
2. dist's stock publish job pushes straight to the tap's `main`, which the
   org ruleset rejects. Hand-edit the generated `publish-homebrew-formula` job
   in `.github/workflows/release.yml` to push a `<formula>-vX.Y.Z` branch
   instead, as keenable-cli's does, and keep `allow-dirty = ["ci"]` so
   `dist generate` doesn't undo it.
3. Give that job a deploy key with write access to this repository, stored as
   a secret of a protected `release` environment, not a PAT.
4. Open and merge the tap PR from the release script, as keenable-cli's
   [`tools/release-tap-pr.sh`](https://github.com/keenableai/keenable-cli/blob/main/tools/release-tap-pr.sh)
   does. It checks the formula against the published release before merging.

After the first release has added the formula:

- add a row to the table at the top of this README;
- in the same PR, add the formula to the `case` at the top of
  [`scripts/smoke-test.sh`](scripts/smoke-test.sh): its binary name, and the
  completions and man pages its archive ships (leave them empty if it has
  none). Without an entry it gets only the common checks: on `PATH`, exact
  version, `--help`.

CI and `scripts/check.sh` pick up every file in `Formula/` on their own.

### Layout

```text
Formula/                    generated formulae, one per project (do not hand-edit)
scripts/check.sh            run all formula checks locally
scripts/smoke-test.sh       post-install test, used by CI and check.sh
scripts/verify-checksums.sh   download every archive a formula lists, check each sha256
scripts/test-verify-checksums.sh  offline test: layouts the verifier can't read must fail
scripts/gitleaks-selftest.sh  regression test for .gitleaks.toml
.github/workflows/          formula checks and secret scanning
.github/actions/            shared steps: Homebrew + this tap, gitleaks install
.gitleaks.toml              shared secret-scanning policy
```
