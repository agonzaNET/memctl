# Guides

Setups beyond the basic one in the [README](../../README.md), where an MCP
client on your machine starts `memctl mcp` itself. Each guide is a recipe:
what to install, the configuration, and how to check that it works. The
design ([`docs/design/solution-design.md`](../design/solution-design.md))
stays the source of truth; when a guide and the design disagree, the design
wins.

| Guide | What it sets up |
|---|---|
| [Use memctl in Claude Desktop](claude-desktop.md) | memctl as a Claude Desktop extension or from its configuration file: install, update, check, one extension per notes folder |
| [Host memctl on a server](server.md) | One notes folder on a Linux server, reached over the network through agentgateway, for Claude Code and Claude Desktop |
| [Back up a notes folder](backup.md) | A scheduled `git push` of the notes folder to a private remote, with a launchd agent on macOS |
