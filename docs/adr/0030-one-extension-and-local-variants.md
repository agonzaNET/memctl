# ADR-0030 - Build one `memctl` extension from the repository and keep personal variants local (supersedes ADR-0029, amends ADR-0024)

## Status

Accepted

**Area:** Build

## Context

ADR-0024 builds a Claude Desktop extension per notes root with
`make mcpb MCPB_NAME=<name>`, and ADR-0029 let a bundle take its icon from
`mcpb/icons/<name>.png`. Both served the maintainer's own instances, and
ADR-0029 put their names and icons into the repository, which is public.

The repository should hold the product, not one person's setup. What the
product needs is one extension, `memctl`. A person who runs several notes
roots side by side still needs several extensions, because Claude Desktop
installs one copy of an extension per name (ADR-0024), but the names, icons
and make targets of those extensions are theirs, not the project's.

## Decision

> We will build one extension, `memctl`, from the repository, and let each
> person build their own variants with make variables and a git-ignored
> `local.mk`, so that no personal instance name or icon is committed.

- `make mcpb` builds `dist/memctl_<X.Y.Z>_darwin_arm64.mcpb`: name and
  display name `memctl`, icon `mcpb/icon.png`. This is the extension the
  project documents and supports.
- A variant is the same bundle with another name and, optionally, another
  icon: `make mcpb MCPB_NAME=<name> MCPB_ICON=<path to a PNG>`. `MCPB_ICON`
  defaults to `mcpb/icon.png`. `scripts/mcpb-build.sh` takes the icon as an
  optional fourth argument.
- The `Makefile` includes `local.mk` when it exists (`-include local.mk`).
  `local.mk` and the folder `local/` are git-ignored. A person keeps there
  the targets of their variants and, if they like, their icons, for
  example:

  ```make
  work: ; $(MAKE) mcpb MCPB_NAME=work MCPB_ICON=local/icons/work.png
  ```

- `mcpb/icons/`, the per-name icon lookup and `MCPB_ICON_DIR` are removed.
- The release workflow also builds `memctl_<X.Y.Z>_darwin_arm64.mcpb` with
  the same script and publishes it as a release asset, listed in
  `SHA256SUMS`. It contains the darwin/arm64 binary of the release, so the
  SBOM of the darwin archive describes it as well. This replaces the
  "built by hand, not published" rule of ADR-0024.

## Alternatives Considered

| Alternative | Reason not chosen |
|---|---|
| Keep `mcpb/icons/<name>.png` (ADR-0029) | Puts personal instance names and images into the public repository. |
| Icons and names in a folder outside the clone only, via `MCPB_ICON_DIR` | Works, but each build needs the variables typed out; `local.mk` keeps a person's targets next to the build without committing them. |
| A variant name baked into the manifest by a separate script per variant | More code for the same result; the make variables already cover it. |
| Keep building the bundle by hand only | The extension is the easiest install path; a public project should publish it with each release. |

## Consequences

- **Positive:** The repository holds one product extension and no personal
  instance names or images.
- **Positive:** A person's variants are rebuilt with one make target and
  survive `git pull`, because `local.mk` and `local/` are never touched by git.
- **Positive:** Users get the extension from the release page without Node.js.
- **Negative:** The release workflow needs Node.js and the pinned MCPB CLI.
- **Negative:** A fresh clone has no variants; a person copies their
  `local.mk` and icons into it.
- **Risk / Note:** The bundle is not signed (ADR-0024). A bundle downloaded
  with a browser may carry the macOS quarantine attribute.

## References

- ADR-0024 (extension bundle), ADR-0029 (icon per extension, superseded),
  ADR-0012 and ADR-0028 (release workflow), ADR-0027 (SBOMs).
