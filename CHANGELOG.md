# Changelog

All notable changes to memctl are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to
[Semantic Versioning](https://semver.org/spec/v2.0.0.html). See
[`docs/agents/changelog.md`](docs/agents/changelog.md) for how to maintain this
file, and ADR-0007 for why it exists.

## [Unreleased]

<!--
Add entries as changes land, under the heading that applies:
Added · Changed · Deprecated · Removed · Fixed · Security
At a release, rename this section to `## [X.Y.Z] - YYYY-MM-DD`, open a fresh
`## [Unreleased]` above it and move this comment up. See
docs/agents/changelog.md.
-->

### Added

- A guide to host a notes folder on a server behind agentgateway, reached
  over the network by Claude Code and Claude Desktop, without
  authentication: [`docs/guides/server.md`](docs/guides/server.md).
- A guide to back up a notes folder with a scheduled `git push` to a private
  remote, run by a launchd agent on macOS:
  [`docs/guides/backup.md`](docs/guides/backup.md).
- A guide to use memctl in Claude Desktop, as an extension or from its
  configuration file: where things are, updates, checking the connection and
  one extension per notes folder:
  [`docs/guides/claude-desktop.md`](docs/guides/claude-desktop.md). The
  README keeps the short version.

## [0.1.0] - 2026-12-08

The first public release. Development versions before it were not published;
the specs, plans and ADRs that name them describe that history.

### Added

- `memctl mcp --root DIR` serves a folder of Markdown notes to an MCP client
  over stdio. The folder should be a git repository; every change is
  committed there.
- Read tools: `note_read` (a note or one section, with its resolved links),
  `search` (BM25F full-text ranking with type, tag and folder filters; each
  hit shows the line that matches best, cut around the match), `context`
  (relations, links and backlinks up to three hops, with `edges` `all` or
  `start`) and `list` (notes by folder, type or tag). A note is addressed by
  its relative path, its title or an alias; an unknown ref gets suggestions,
  including near names such as `cisco1` for `cisco` (spec: SPEC-0002,
  SPEC-0004).
- `search` indexes identifiers such as `TK-104`, `192.0.2.15` or `4.2.1-h3`
  whole as well as in parts: an identifier finds only the notes that hold all
  of it, and one part (`104`) still finds it inside identifiers
  (spec: SPEC-0002).
- Write tools: `note_write` creates a note in a file named after its title
  and never overwrites; `note_edit` appends, replaces a section or replaces
  one exact piece of text, and refuses with `conflict` when the note changed
  since the `sha256` from `note_read`; `note_move` renames or moves a note and
  keeps old links working through `aliases`; `note_delete` removes a note and
  names the notes whose links now point nowhere. Each result lists unresolved
  links (spec: SPEC-0007).
- Edits made in any editor are picked up at the next tool call
  (spec: SPEC-0003).
- Git history: tool writes are committed in the background, one commit per
  burst of writes, naming the paths, never pushed; changes made outside
  memctl get their own `memory: external change <path>` commits. Pending
  writes are committed before memctl exits. `--git-author` (or
  `MEMCTL_GIT_AUTHOR`) sets the author; the default is
  `memctl <memctl@localhost>` (spec: SPEC-0003, SPEC-0008).
- Several MCP clients on one machine can share a notes folder, such as
  Claude Desktop's chats and its Cowork and Code sessions: the first
  `memctl mcp` serves the folder and later ones pass their client's messages
  to it over a socket in `.memory/` (spec: SPEC-0006, SPEC-0009).
- `--scope TEXT` (or `MEMCTL_SCOPE`): one line that tells the agent what a
  notes folder holds, appended to the server instructions and every tool
  description, for agents that use several memctl servers (spec: SPEC-0011).
- The server instructions and the `note_write` and `note_edit` descriptions
  tell the agent how to write a note that search finds: one subject per note,
  exact identifiers, the `## Observations` and `## Relations` sections, links
  by path and tags in the frontmatter (spec: SPEC-0012).
- `memctl check --root DIR` reports parse problems, unsupported Markdown,
  dangling, ambiguous and stale links and a missing git repository; it exits
  1 when there are errors (spec: SPEC-0005). `memctl version` prints the
  version.
- Releases for Linux (amd64, arm64) and macOS (Apple silicon), each archive
  with a CycloneDX SBOM, and `SHA256SUMS`; tested on macOS and checked with
  `govulncheck` before they are built (ADR-0012, ADR-0020, ADR-0022,
  ADR-0027).
- A Claude Desktop extension, `memctl_<version>_darwin_arm64.mcpb`, in each
  release: opening it installs memctl with its own binary and asks for the
  notes folder and an optional scope. `make mcpb` builds it;
  `MCPB_NAME` and `MCPB_ICON` build a variant under another name for a
  second notes folder (ADR-0024, ADR-0030).

[Unreleased]: https://github.com/agonzaNET/memctl/compare/v0.1.0...HEAD
[0.1.0]: https://github.com/agonzaNET/memctl/releases/tag/v0.1.0
