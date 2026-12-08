#!/usr/bin/env bash
#
# release-build.sh — build the release assets of memctl.
#
#   scripts/release-build.sh X.Y.Z OUTDIR
#
# For each release target of ADR-0012 (linux/amd64, linux/arm64,
# darwin/arm64), runs `make build` with VERSION=X.Y.Z and writes to OUTDIR:
#
#   memctl_X.Y.Z_<os>_<arch>.tar.gz    memctl, LICENSE and README.md
#   memctl_X.Y.Z_<os>_<arch>.cdx.json  the CycloneDX SBOM of that binary
#                                      (ADR-0027)
#
# then the Claude Desktop extension memctl_X.Y.Z_darwin_arm64.mcpb with
# mcpb-build.sh (ADR-0030; its binary is the darwin/arm64 one above, so that
# SBOM describes it), and SHA256SUMS over all of them. The SBOMs are made by
# cyclonedx-gomod (pinned below) with the build constraints of each binary.
# When HEAD is the tag vX.Y.Z, each SBOM's main component MUST carry that
# version; otherwise (a local `make dist` before tagging) a note names the
# version it carries. Needs network: the tool and the module sources for
# license detection come from the Go module proxy, and Node.js runs the MCPB
# CLI. Used by the release workflow and by `make dist`; see stage plan 0003.

set -euo pipefail

# Raised by hand, like the action pins in .github/workflows/release.yml.
CYCLONEDX_GOMOD_VERSION=v1.12.0
CYCLONEDX_SPEC_VERSION=1.6

version=${1:-}
out=${2:-}
targets=("linux/amd64" "linux/arm64" "darwin/arm64")

if ! [[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || [ -z "$out" ]; then
	echo "usage: release-build.sh X.Y.Z OUTDIR" >&2
	exit 2
fi

repo=$(cd "$(dirname "$0")/.." && pwd)
main=$(sed -n 's/^MAIN *:= *//p' "$repo/Makefile")
[ -n "$main" ] || { echo "release-build: no MAIN in Makefile" >&2; exit 1; }
mkdir -p "$out"
out=$(cd "$out" && pwd)
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT

# Archive members owned by root rather than the build user, where tar can.
owner=()
if tar --version 2>/dev/null | grep -q 'GNU tar'; then
	owner=(--owner=0 --group=0 --numeric-owner)
fi

# The SBOM tool is built for the machine this runs on, not for a target.
env -u GOOS -u GOARCH -u GOFLAGS GOBIN="$stage/tools" \
	go install "github.com/CycloneDX/cyclonedx-gomod/cmd/cyclonedx-gomod@$CYCLONEDX_GOMOD_VERSION"

tagged=false
if git -C "$repo" describe --tags --exact-match --match "v$version" >/dev/null 2>&1; then
	tagged=true
fi

assets=()
for t in "${targets[@]}"; do
	goos=${t%/*}
	goarch=${t#*/}
	name="memctl_${version}_${goos}_${goarch}"
	make -C "$repo" --no-print-directory build GOOS="$goos" GOARCH="$goarch" VERSION="$version" BIN_DIR="$stage/$name"
	cp "$repo/LICENSE" "$repo/README.md" "$stage/$name/"
	chmod 0755 "$stage/$name/memctl"
	chmod 0644 "$stage/$name/LICENSE" "$stage/$name/README.md"
	tar -C "$stage/$name" "${owner[@]}" -czf "$out/$name.tar.gz" memctl LICENSE README.md

	# The SBOM of this binary, with its build constraints (ADR-0027).
	sbom="$name.cdx.json"
	(
		cd "$repo"
		GOOS="$goos" GOARCH="$goarch" CGO_ENABLED=0 GOFLAGS='' \
			"$stage/tools/cyclonedx-gomod" app \
			-json -std -licenses \
			-output-version "$CYCLONEDX_SPEC_VERSION" \
			-main "$main" \
			-output "$out/$sbom" \
			.
	) 2> "$stage/sbom.log" || { cat "$stage/sbom.log" >&2; echo "release-build: cyclonedx-gomod failed for $t" >&2; exit 1; }

	got=$(jq -r --arg spec "$CYCLONEDX_SPEC_VERSION" '
		if .bomFormat == "CycloneDX" and .specVersion == $spec and (.components | length) > 0
		then .metadata.component.version else "INVALID" end' "$out/$sbom")
	if [ "$got" = INVALID ] || [ -z "$got" ]; then
		echo "release-build: $sbom is not a CycloneDX $CYCLONEDX_SPEC_VERSION SBOM with components" >&2
		exit 1
	fi
	if $tagged; then
		if [ "$got" != "v$version" ]; then
			echo "release-build: HEAD is tagged v$version, but $sbom names version '$got'" >&2
			exit 1
		fi
	else
		echo "release-build: note: HEAD is not the tag v$version; $sbom names version '$got'" >&2
	fi

	assets+=("$name.tar.gz" "$sbom")
done

# The project's Claude Desktop extension (ADR-0030).
bash "$repo/scripts/mcpb-build.sh" "$version" memctl "$out"
assets+=("memctl_${version}_darwin_arm64.mcpb")

if command -v sha256sum >/dev/null; then
	(cd "$out" && sha256sum "${assets[@]}" > SHA256SUMS)
else
	(cd "$out" && shasum -a 256 "${assets[@]}" > SHA256SUMS)
fi
echo "release-build: ${#targets[@]} archives, ${#targets[@]} SBOMs, the extension and SHA256SUMS in $out"
