# ADR-0029 - Give each Claude Desktop extension its own icon when the repository has one (amends ADR-0024)

## Status

Superseded by ADR-0030

**Area:** Build

## Context

ADR-0024 builds one Claude Desktop extension per notes root (`make mcpb
MCPB_NAME=<name>`), and every bundle carries the same icon,
`mcpb/icon.png`. The maintainer runs two extensions side by side,
`work` and `journal`. On 2026-12-08, after the 0.5.0 bundles were
installed, both showed the same icon: an earlier `journal` bundle had carried
another image, put in by hand outside the repository, and the rebuild from the
repository replaced it. The icon is how the maintainer tells the extensions
apart in Claude Desktop, so a bundle built from the repository must be able
to carry its own.

## Decision

We will let `scripts/mcpb-build.sh` take the icon of bundle `NAME` from
`mcpb/icons/NAME.png` when that file exists, and from `mcpb/icon.png`
otherwise. The staged file is always `icon.png`, as the manifest names it.

- The icon folder can be set with the environment variable `MCPB_ICON_DIR`
  (default `mcpb/icons`), so that `scripts/mcpb-build.test.sh` checks both
  cases without writing into the repository.
- An icon in `mcpb/icons/` follows the same rule as `mcpb/icon.png`: a PNG the
  project may ship, with any credit its license requires in the README.

## Alternatives Considered

| Alternative | Reason not chosen |
|---|---|
| Keep one icon for every bundle | The extensions look the same in Claude Desktop, which is the problem. |
| An `MCPB_ICON=<path>` make variable only | The icon would come from outside the repository and be lost on the next build, as happened here. |
| An icon field in the extension's settings | MCPB has no such setting; the icon is part of the bundle. |

## Consequences

- **Positive:** A rebuilt extension keeps its icon, because the icon lives in
  the repository next to the default one.
- **Positive:** A name without its own icon builds exactly as before.
- **Negative:** Personal instance names (`journal`) appear as file names in a
  public repository.
- **Note:** The license of each added icon is checked by hand, as for
  `mcpb/icon.png`.

## References

- ADR-0024 (Claude Desktop extension bundle).
