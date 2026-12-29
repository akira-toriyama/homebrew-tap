# homebrew-tap

The Homebrew tap for the macOS apps and command-line tools of
[akira-toriyama](https://github.com/akira-toriyama).

```sh
brew install akira-toriyama/tap/<name>
```

## Change a formula or a cask in its project, not here

A release of the project writes its file in this repository:

| File | Source | Written by |
|---|---|---|
| `Formula/<name>.rb`: chord, facet, glance, halo, perch, wand | `packaging/homebrew/<name>.rb` in the app's repository | the app's `update-tap.yml`, when a release is published |
| `Casks/<name>.rb`: cifail, pare, prq, quern | [`goreleaser.yaml`](https://github.com/akira-toriyama/.github/blob/main/actions/go-release/goreleaser.yaml) in `.github`, one for all four | the tool's `update-tap.yml`, when a release is published |
| `Casks/<name>.rb`: furrow, glyph | `.goreleaser.yaml` in the tool's repository | the workflow that builds the release |

When a formula here holds an edit that the app's own file lacks, the next release
of that app does not reach this tap: `update-tap.yml` refuses to overwrite the
edit. [Releasing a family app](https://github.com/akira-toriyama/.github/blob/main/docs/app-release.md)
says how a change to a formula ships and what to do after a refusal.

## CI

[`formula.yml`](.github/workflows/formula.yml) runs `brew install`, `brew test`
and `brew audit --strict` on each formula that a commit changes. When a formula
fails on `main`, the workflow opens the issue `formula red on main: <name>`, and
closes it after the next green run.

[`cask.yml`](.github/workflows/cask.yml) tests each cask that a commit changes, on
macOS and on Linux. It installs the cask, compares what `<name> --version` prints
with the cask's version, checks the sha256 of every platform's archive, and
uninstalls the cask. Its issue is `cask red on main: <name>`.
