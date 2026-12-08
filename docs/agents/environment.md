# environment.md — Development environment

Where this project is developed and how to get a working toolchain. Read this
before running build, test or install commands. The *why* is
[ADR-0012](../adr/0012-build-targets-and-development-environment.md); this file
is the *how*.

`memctl` has no deployment host: the MCP client starts it as a child process on
the user's machine (design D1). The machine that builds it and the machine that
runs it are often the same.

---

## ADRs governing this area

Read the **foundational ADRs** (see
[`adr.md`](adr.md#foundational-adrs--always-in-force)) plus the area-local ADRs
in Area **Build** in the [ADR index](../adr/README.md#index).

---

## Where to develop

A dedicated Linux VM (for example one managed by Lima or Colima) is the
recommended setup: it keeps an agent's tool permissions away from personal
files. A laptop works too; the build and the tests are the same on macOS and
Linux.

> **Keep the tree off a host share.** A checkout on a share from the host (a
> virtiofs mount under `/Users/…`) shares `.git/index` with any git that runs
> on the host, for example a desktop app that polls `git status`, and two gits
> writing one index can record the deletion of most of the repository. If the
> tree must stay on a share, check `git show --stat` after each commit.

## Bootstrapping the toolchain

`mise` owns the language toolchain; the OS package manager owns the rest.

**1. Supporting packages** (once per machine): `make`, `git`, `curl`, `jq`.
On Ubuntu:

```bash
sudo apt-get update && sudo apt-get install -y make git curl jq
```

**2. `mise`** (once per machine), then activate it in your shell:

```bash
curl -fsSL https://mise.run | sh && echo 'eval "$(~/.local/bin/mise activate bash)"' >> ~/.bashrc
```

**3. The pinned toolchain** — from the repo root, reading [`.mise.toml`](../../.mise.toml):

```bash
mise install
go version
```

When the `go` directive in `go.mod` rises, raise the pin in `.mise.toml` to at
least it in the same commit. Nothing enforces that they agree.

## The development loop

```bash
make build      # bin/memctl for this machine (CGO_ENABLED=0; version X.Y.Z on a vX.Y.Z tag, X.Y.(Z+1)-dev.<commits>.g<sha> after it)
make test       # go test ./...
make verify     # test + vet + fmt-check + check-docs + script tests — the gate of workflow Phase 4
```

`make verify` runs the regression tests of the scripts
([`check-docs.test.sh`](../../scripts/check-docs.test.sh),
[`release-notes.test.sh`](../../scripts/release-notes.test.sh),
[`mcpb-build.test.sh`](../../scripts/mcpb-build.test.sh) and
[`check-public.test.sh`](../../scripts/check-public.test.sh)) too; add a
case when you change one of those scripts.

For the Claude Desktop extension (ADR-0024, ADR-0030): `make mcpb` writes
`dist/memctl_<version>_darwin_arm64.mcpb`; `MCPB_NAME=<name>` and
`MCPB_ICON=<png>` build a variant under another name, for a second notes
root. Keep your own variants in a git-ignored `local.mk`, never in the
repository (ADR-0031). It runs the pinned MCPB CLI through
`npx`, so it needs Node.js and network access to the npm registry; `make
verify` does not (its test stubs the CLI). Set `MCPB` to use another CLI
command.

For a one-off binary for another platform:
`make build GOOS=linux GOARCH=amd64`.

## Releasing

Releases for `linux/amd64`, `linux/arm64` and `darwin/arm64` are published by
the GitHub Actions workflow `.github/workflows/release.yml` (ADR-0012, stage
plan 0003). Pushing a `vX.Y.Z` tag starts it (ADR-0028); nothing builds on a
push to a branch. The maintainer releases:

0. After pushing `main`, run the tests on macOS
   (`gh workflow run test-macos.yml -f ref=main`, ADR-0022); a failure
   there is fixed before tagging.
1. In a commit on `main`, rename `## [Unreleased]` in `CHANGELOG.md` to
   `## [X.Y.Z] - YYYY-MM-DD`, open a new empty `## [Unreleased]` above it
   (move the HTML maintenance comment up with it), and update the link
   references (ADR-0007, ADR-0008).
2. Optionally, `make dist VERSION=X.Y.Z` builds the same archives, SBOMs and
   extension locally. It needs the Go module proxy (the SBOM tool and the
   module sources for license detection), `jq` and Node.js (the MCPB CLI); before the tag, the SBOMs carry a
   pseudo-version and the script says so.
3. Tag the commit `vX.Y.Z` (`git tag -a vX.Y.Z -m "memctl X.Y.Z"`) and push
   `main` and the tag. Pushing the tag is the release.
4. The workflow starts on the tag push. It runs the macOS tests on
   the tag (ADR-0022), then `make verify` and
   `govulncheck` (ADR-0020) on the tag, builds the archives, one CycloneDX
   SBOM per archive (ADR-0027), the extension (ADR-0030) and `SHA256SUMS`,
   and creates the release with the CHANGELOG section as notes. It fails without that section, and never
   replaces an existing release. To retry a run that failed before the
   release was created: Actions → release → Run workflow, or
   `gh workflow run release.yml -f tag=vX.Y.Z`.

Agents prepare step 1 when asked; steps 3 and 4 are the maintainer's.

## Running it locally

Point an MCP client at the local binary and a scratch notes root, never at
your real notes while developing:

```bash
mkdir -p /tmp/memctl-notes && git -C /tmp/memctl-notes init
claude mcp add memctl-dev -- "$PWD/bin/memctl" mcp --root /tmp/memctl-notes
```

`memctl check --root /tmp/memctl-notes` runs without the instance lock and
without a client.

The tests never need a client, a network or real notes: they build notes roots
in temp directories, and drive the tools through an in-memory MCP client.

## Agent tool permissions

Agent permissions are committed in `.claude/settings.json`, so the trust
boundary is reviewable rather than re-decided each session:

- **Pre-approved:** the read-and-verify loop — `go build`/`test`/`vet`/`fmt`,
  `make build`/`test`/`verify`, `scripts/check-docs.sh` and its test,
  `mise install` and the read-only `mise` commands, read-only `git`, local
  commits (`git add`, `git commit`), and ordinary file inspection.
- **Still asks:** anything outward-facing or host-mutating — `sudo`,
  `git push`, `git tag`, `gh`, package installation, `curl`, and a `find` that
  deletes, runs a command or writes a file.
- **Denied:** recursive deletes outside the repo, history rewrites, and reading
  secret material (`*.pem`, `*.key`, `.env`, `*.env`, `~/.ssh`).

Adjust the lists there rather than disabling permissions wholesale.
