# ADR-0028 - Start the release workflow when a vX.Y.Z tag is pushed (amends ADR-0012, ADR-0022)

## Status

Accepted

**Area:** Build

## Context

[ADR-0012](0012-build-targets-and-development-environment.md) starts the
release workflow only by hand (`workflow_dispatch`, input: an existing
`vX.Y.Z` tag), "until it has run a few times", and leaves an automatic
trigger on tag push to a later decision.
[ADR-0022](0022-macos-tests-before-release.md) keeps that rule: nothing runs
on push or tag.

The workflow has since published v0.1.0 to v0.4.1. Each release was the same
two steps: push the tag, then start the workflow with that same tag. The
second step adds nothing the tag does not already say, and a forgotten start
leaves a pushed tag without a release. The service template
(`template-api-go`, its ADR-0045) starts its release workflow on tag push.

The checks that make a release deliberate do not depend on the manual start:
the macOS tests on `main` before tagging (ADR-0022), and, on the tag,
`make verify`, `govulncheck` ([ADR-0020](0020-vulnerability-check-in-release-workflow.md)),
the release-notes section and the SBOM version check
([ADR-0027](0027-cyclonedx-sbom-release-asset.md)), each of which stops the
release.

## Decision

> We will start `.github/workflows/release.yml` when a tag matching
> `v[0-9]+.[0-9]+.[0-9]+` is pushed, and keep `workflow_dispatch` with an
> existing tag as input, to retry a run that failed before the release was
> created.

- **Trigger.** `push` of a tag matching `v[0-9]+.[0-9]+.[0-9]+`; no branch,
  `schedule` or other trigger. The tag is `inputs.tag` for a manual run and
  `github.ref_name` for a push; the tag check rejects anything not
  `vX.Y.Z`.
- **Unchanged.** The macOS tests run on the tag first (ADR-0022); then
  `make verify`, `govulncheck`, the archives, SBOMs and `SHA256SUMS`. The
  workflow never pushes code, never creates or moves tags, and fails if the
  release exists.
- **Pushing the tag is the release.** The maintainer runs the macOS tests on
  `main` and tags only when they and `make verify` pass, as before; pushing
  the tag now also publishes it. Tags stay reserved for the maintainer.
- `test-macos.yml` keeps its own triggers (by hand for any ref, and called by
  the release workflow); it still does not run on push.

## Alternatives Considered

| Alternative | Reason not chosen |
|---|---|
| Keep the manual start (ADR-0012) | Two steps that say the same thing; a forgotten start leaves a tag without a release. |
| Push trigger only, no `workflow_dispatch` | A run that fails before the release is created (a runner fault, a vulnerability published meanwhile) could only be retried by moving or re-pushing the tag. |
| Create a draft release on tag push, published by hand | Keeps a manual step for the same reason the manual start existed; the checks already stop a bad release. |
| Release on every push to `main` with a computed version | Versions are chosen by hand from the changelog (ADR-0007, ADR-0008); a push is not a release. |

## Consequences

- **Positive:** One step publishes a release, as in the service template.
- **Positive:** No pushed `vX.Y.Z` tag is left without a release run.
- **Negative:** A tag pushed by mistake starts a release; the checks above
  stop only a broken one, not an unintended one. Delete the release and the
  tag if that happens.
- **Risk / Note:** Tags created with the workflow token start no workflow; the
  maintainer pushes tags with their own credentials, so they do.

## References

- [ADR-0012](0012-build-targets-and-development-environment.md) — build targets and the release workflow.
- [ADR-0022](0022-macos-tests-before-release.md) — macOS tests before a release.
- GitHub Actions, `on.push.tags`: https://docs.github.com/en/actions/writing-workflows/workflow-syntax-for-github-actions#onpushbranchestagsbranches-ignoretags-ignore
