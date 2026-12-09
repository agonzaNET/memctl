# Use memctl in Claude Desktop

Claude Desktop starts `memctl mcp` itself, in one of two ways: as an
extension (a `.mcpb` bundle) or from an entry in its configuration file. The
[README](../../README.md#use-it-from-an-mcp-client) has the short version;
this guide adds where things are, how to check the connection, updates, and
one extension per notes folder.

The extension and this guide are for macOS on Apple silicon; Windows is not supported.

## Extension or configuration file

| | Extension | Configuration file |
|---|---|---|
| memctl binary | inside the bundle | one you installed ([Install](../../README.md#install)) |
| Setup | open the file, fill in a form | edit JSON, restart Claude Desktop |
| Flags | `--root` and `--scope` only | all ([Flags](../../README.md#flags)) |
| Several notes folders | one extension per name | one entry per folder |

Use the extension unless you need another flag, such as `--git-author` or
`--log-level`.

## The extension

### Install

Download `memctl_<version>_darwin_arm64.mcpb` and `SHA256SUMS` from the
[releases](https://github.com/agonzaNET/memctl/releases) and check it:

```sh
shasum -a 256 -c --ignore-missing SHA256SUMS
```

Open the file (double-click it, or drag it onto Claude Desktop). Claude
Desktop shows the extension and asks for:

- **Notes folder** (required): the folder memctl serves. Make it a git
  repository first (`git init`) so every change is recorded.
- **Scope** (optional): one line, up to 200 characters, that says what the
  folder holds (see [Several notes folders](../../README.md#several-notes-folders)).

The extension starts `memctl mcp --root <folder>` with the scope, the
default log level and the default git author. Its name, `memctl`, is the
server name Claude Desktop shows and the prefix of its tools
(`memctl__search`).

The bundle is not signed. A bundle downloaded with a browser may carry the
macOS quarantine attribute; if Claude Desktop refuses it, remove the
attribute: `xattr -d com.apple.quarantine memctl_<version>_darwin_arm64.mcpb`.

### Update

Open the `.mcpb` of the new release the same way. Claude Desktop replaces
the installed extension of the same name; the notes folder and its history
stay as they are.

### Remove

Claude Desktop's settings, **Extensions**, then memctl, then uninstall. The
notes folder and its history stay as they are.

### One extension per notes folder

Claude Desktop installs one copy of an extension per name, so a second notes
folder needs a second extension with its own name, and an icon of its own
helps to tell them apart. Build it from the source (needs Node.js; see
[Building from source](../../README.md#building-from-source)) with
`MCPB_NAME` and, optionally, `MCPB_ICON`:

```sh
make mcpb MCPB_NAME=work MCPB_ICON=$HOME/icons/work.png   # dist/work_<version>_darwin_arm64.mcpb
```

The name becomes the server name and the tool prefix (`work__search`). To
keep such builds at hand, put them in a `local.mk` in the repository folder;
the `Makefile` includes it, and git ignores it and a `local/` folder:

```make
work: ; $(MAKE) mcpb MCPB_NAME=work MCPB_ICON=local/icons/work.png
```

## The configuration file

Claude Desktop reads
`~/Library/Application Support/Claude/claude_desktop_config.json`. Its
settings open the file for you: **Developer**, then **Edit Config**. Use
absolute paths; `~` is not expanded there. One entry per notes folder, each
under its own server name and with its own scope:

```json
{
  "mcpServers": {
    "work": {
      "command": "/Users/you/.local/bin/memctl",
      "args": ["mcp", "--root", "/Users/you/work-notes",
               "--scope", "Work documents of my team. No personal notes."]
    },
    "personal": {
      "command": "/Users/you/.local/bin/memctl",
      "args": ["mcp", "--root", "/Users/you/personal-notes",
               "--scope", "My personal notes: family, home lab, hobbies. No work documents.",
               "--git-author", "Alex Example <alex@example.org>"]
    }
  }
}
```

Quit Claude Desktop completely (⌘Q, not only the window) and start it again
to apply a change. To update memctl, replace the binary and restart Claude
Desktop the same way.

## Check it

- **Settings.** An extension is listed under **Extensions**, a configuration
  entry under **Developer**, each with its state. A server that fails to
  start shows an error there.
- **A chat.** In a new chat, ask Claude which memory tools it has. It names
  the eight tools with the server name as prefix.
- **The log.** Claude Desktop writes each server's output, memctl's JSON log
  lines included, to `~/Library/Logs/Claude/mcp-server-<name>.log`:

  ```sh
  tail -f ~/Library/Logs/Claude/mcp-server-memctl.log
  ```

A write from a chat is committed in the notes folder a few seconds later:

```sh
git -C /Users/you/work-notes log --stat -3
```

Claude Desktop's chats and its Cowork and Code sessions all use the same
notes folder at once; see
[Several clients on one notes folder](../../README.md#several-clients-on-one-notes-folder).
