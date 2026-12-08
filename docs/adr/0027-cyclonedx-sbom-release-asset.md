# ADR-0027 - Attach a CycloneDX SBOM of each release binary to every release (amends ADR-0012)

## Status

Accepted

**Area:** Build

## Context

`govulncheck` in the release workflow ([ADR-0020](0020-vulnerability-check-in-release-workflow.md))
checks a release once, on the day it is built. Vulnerabilities are published
later, and the question then is "which released version contains module X at
version Y, or Go 1.26.N?". Answering it from the source needs a checkout of the
right tag and a Go toolchain; vulnerability scanners and security reviews
expect a software bill of materials (SBOM) instead.

CycloneDX is the OWASP SBOM standard (also ECMA-424), read by scanners such as
OWASP Dependency-Track, Grype and Trivy. The OWASP CycloneDX project ships
`cyclonedx-gomod`, which builds an SBOM from the Go module graph. Its `app`
mode includes only the modules linked into one main package, under the build
constraints given in the environment, so the SBOM lists what is in the binary
and not what `go.mod` merely requires (test dependencies, tools).

The service template (`template-api-go`, its ADR-0046) attaches one such SBOM
to its single `linux/amd64` archive. memctl releases three archives
([ADR-0012](0012-build-targets-and-development-environment.md)): linux/amd64,
linux/arm64 and darwin/arm64. The modules linked into a binary can differ by
target (files with build constraints), so one SBOM does not describe all
three.

## Decision

> We will attach `memctl_X.Y.Z_<os>_<arch>.cdx.json`, a CycloneDX JSON SBOM,
> for each release archive, made by `cyclonedx-gomod app` at a fixed version
> in `scripts/release-build.sh`, and list the SBOMs in `SHA256SUMS`.

- **Scope.** The main package of the `Makefile` (`MAIN`), with the build
  constraints of each release binary: its `GOOS` and `GOARCH`,
  `CGO_ENABLED=0`, no `GOFLAGS`. One SBOM per archive.
- **Content.** `-std` adds the Go standard library as a component with the Go
  version that built the binary, so a Go vulnerability matches the SBOM;
  `-licenses` adds the detected licenses as evidence (not asserted); the spec
  version is fixed with `-output-version 1.6`.
- **Version.** Built from the tag, the SBOM's main component carries the tag
  `vX.Y.Z`; `release-build.sh` fails if it does not. The release workflow
  checks out the tag with full history (`fetch-depth: 0`) so the tool can read
  it. `make dist` before tagging builds SBOMs with a pseudo-version and says
  so.
- **Checks.** `release-build.sh` fails when a file is not a CycloneDX SBOM of
  the fixed spec version with at least one component.
- **Tool version.** `cyclonedx-gomod` is installed with `go install …@vX.Y.Z`
  inside the script, not added to `go.mod`, so it is not part of the module
  graph, the import-scan test ([ADR-0010](0010-one-importer-per-third-party-module.md)),
  ADR-0011's list of modules, or the SBOM. It is raised by hand, like the
  action pins and `govulncheck`.

## Alternatives Considered

| Alternative | Reason not chosen |
|---|---|
| One SBOM, of the linux/amd64 binary, as in the template | The darwin and arm64 binaries would have none of their own, and the modules linked can differ by target. |
| SPDX | The other common SBOM standard; CycloneDX is the OWASP one, and its Go tool reads the module graph directly. |
| `cyclonedx-gomod mod` | Lists every module of `go.mod`, also those not linked into the binary; overstates what is released. |
| `cyclonedx-gomod bin` on the built binary | Reads only the embedded build info: no license detection, and the tool's own guidance is `app` for distributors. |
| Syft or another generic scanner (for example `anchore/sbom-action`) | One more action and tool for a Go binary, with less exact module selection than the Go tool. |
| GitHub's dependency-graph SBOM export | SPDX, and describes the repository, not the release binaries. |
| A signed attestation (`actions/attest-sbom`) | No consumer asks for one yet; it can be added later as its own decision. |

## Consequences

- **Positive:** Each release says, in a standard format, which modules and
  which Go version are in each binary; a scanner can recheck old releases
  against new vulnerabilities without the source.
- **Positive:** The SBOMs are built by the same script as the archives, so
  `make dist` shows locally what the release will carry.
- **Negative:** Building the SBOMs needs the Go module proxy (the tool, and
  the module sources for license detection); `make dist` is no longer
  offline. `make verify` is unchanged.
- **Negative:** Three more release assets.
- **Risk / Note:** The SBOMs are not signed; their integrity rests on
  `SHA256SUMS` in the same release, as for the archives. Detected licenses
  are evidence, not a legal statement.

## References

- [ADR-0012](0012-build-targets-and-development-environment.md) — build targets and the release workflow.
- [ADR-0020](0020-vulnerability-check-in-release-workflow.md) — the vulnerability check at release time.
- CycloneDX specification: https://cyclonedx.org/specification/overview/
- `cyclonedx-gomod`: https://github.com/CycloneDX/cyclonedx-gomod
