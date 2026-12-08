# memctl — build and verify targets.
#
#   make build    # bin/memctl for this machine (ADR-0012)
#   make verify   # test + vet + fmt-check + check-docs + check-public + script tests (workflow Phase 4)
#   make hooks    # this clone's git hooks: check-public before each commit and on its message (ADR-0031)
#   make dist VERSION=X.Y.Z   # the release archives and SBOMs in dist/, as the release workflow builds them
#   make mcpb     # the Claude Desktop extension (.mcpb) in dist/ (ADR-0024, ADR-0030)
#
# Releases for linux/amd64, linux/arm64 and darwin/arm64 are published by the
# GitHub Actions release workflow when a vX.Y.Z tag is pushed, or by hand for
# an existing tag (ADR-0012, ADR-0028, stage plan 0003).

BINARY  := memctl
MAIN    := ./cmd/memctl
BIN_DIR := bin

# Name and icon of the Claude Desktop bundle. The project's extension is
# memctl with mcpb/icon.png; another name and icon make a person's own variant,
# for a second notes root (ADR-0024, ADR-0030).
MCPB_NAME ?= memctl
MCPB_ICON ?= mcpb/icon.png

# Version injected into main.version via -ldflags. Only vX.Y.Z tags count. On a
# tag it is "X.Y.Z", the same string as the CHANGELOG heading; after a tag it is
# "X.Y.(Z+1)-dev.<commits>.g<sha>" (".dirty" with local changes), so a test
# build sorts above the last release and Claude Desktop installs its extension
# over that release's.
VERSION ?= $(shell (git describe --tags --match 'v[0-9]*' --always --dirty 2>/dev/null || echo dev) | awk '{ s = $$0; d = ""; if (s ~ /-dirty$$/) { d = ".dirty"; sub(/-dirty$$/, "", s) } if (s ~ /^v[0-9]+\.[0-9]+\.[0-9]+(-[0-9]+-g[0-9a-f]+)?$$/) { sub(/^v/, "", s); n = split(s, a, "-"); split(a[1], v, "."); if (n == 1 && d == "") print a[1]; else print v[1] "." v[2] "." v[3] + 1 "-dev." (n == 1 ? "0" : a[2] "." a[3]) d } else print s (d == "" ? "" : "-dirty") }')
LDFLAGS := -s -w -X main.version=$(VERSION)

# The host platform by default; override for a one-off build, e.g.
#   make build GOOS=linux GOARCH=amd64
GOOS   ?= $(shell go env GOOS)
GOARCH ?= $(shell go env GOARCH)

.DEFAULT_GOAL := help

.PHONY: build
build: ## Build bin/memctl for this machine (CGO_ENABLED=0)
	@mkdir -p $(BIN_DIR)
	CGO_ENABLED=0 GOOS=$(GOOS) GOARCH=$(GOARCH) \
		go build -trimpath -ldflags "$(LDFLAGS)" -o $(BIN_DIR)/$(BINARY) $(MAIN)

.PHONY: test
test: ## Run the full test suite
	go test ./...

.PHONY: vet
vet: ## Run go vet
	go vet ./...

.PHONY: fmt
fmt: ## Format all Go files in place
	gofmt -w .

.PHONY: fmt-check
fmt-check: ## Fail if any Go file is not gofmt-clean
	@unformatted=$$(gofmt -l .); \
	if [ -n "$$unformatted" ]; then \
		echo "gofmt needed on:"; echo "$$unformatted"; exit 1; \
	fi

.PHONY: check-docs
check-docs: ## Check the spec and ADR indexes and the agent-facing tool text
	bash scripts/check-docs.sh

.PHONY: check-public
check-public: ## Check the tracked files for private addresses, e-mail domains and words (ADR-0031)
	bash scripts/check-public.sh

.PHONY: script-tests
script-tests: ## Run the regression tests of the scripts
	bash scripts/check-docs.test.sh >/dev/null
	bash scripts/release-notes.test.sh >/dev/null
	bash scripts/mcpb-build.test.sh >/dev/null
	bash scripts/check-public.test.sh >/dev/null

.PHONY: verify
verify: test vet fmt-check check-docs check-public script-tests ## Full verification gate (workflow Phase 4)

.PHONY: hooks
hooks: ## Install this clone's pre-commit and commit-msg hooks that run check-public (ADR-0031)
	@hooks=$$(git rev-parse --git-path hooks) && mkdir -p "$$hooks" && \
	printf '#!/bin/sh\n# check-public before each commit (ADR-0031; make hooks)\nexec bash scripts/check-public.sh --cached\n' > "$$hooks/pre-commit" && \
	printf '#!/bin/sh\n# check-public on the commit message (ADR-0031; make hooks)\nexec bash scripts/check-public.sh --message "$$1"\n' > "$$hooks/commit-msg" && \
	chmod +x "$$hooks/pre-commit" "$$hooks/commit-msg" && \
	echo "hooks: pre-commit and commit-msg installed in $$hooks"

.PHONY: dist
dist: ## Build the release archives, CycloneDX SBOMs and the extension into dist/ (VERSION=X.Y.Z; needs network and Node.js; ADR-0027, ADR-0030)
	bash scripts/release-build.sh $(VERSION) dist

.PHONY: mcpb
mcpb: ## Build the Claude Desktop extension into dist/ (MCPB_NAME, MCPB_ICON; needs Node.js; ADR-0030)
	bash scripts/mcpb-build.sh $(VERSION) $(MCPB_NAME) dist $(MCPB_ICON)

.PHONY: clean
clean: ## Remove build artifacts
	rm -rf $(BIN_DIR) dist

# A person's own targets, for example their extension variants: git-ignored,
# never committed (ADR-0030). See the README, "Several notes folders".
-include local.mk

.PHONY: help
help: ## Show this help
	@grep -hE '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) \
		| awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-12s\033[0m %s\n", $$1, $$2}'
