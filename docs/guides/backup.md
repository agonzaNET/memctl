# Back up a notes folder

memctl commits every change to the notes folder's git repository, but it
never pushes, pulls or changes branches: getting the notes off the machine is
left to you, by design. This guide pushes the repository to a remote on a
schedule, with a small script and a launchd agent on macOS.

Checked with memctl 0.1.0 on macOS (Apple silicon), with git from Homebrew.

## How it fits together

```text
memctl mcp ──commit per write──▶ ~/notes (git)
                                    │  git push origin HEAD, every 4 hours
                                    ▼
                                 private remote
```

- **Only commits are pushed.** memctl commits a tool write a few seconds after
  the last write of a burst, and an edit made in an editor when it next runs.
  What is not committed yet goes with the next push.
- **One way only.** The script pushes and never pulls. If the remote gets
  commits from elsewhere, the push is refused and the log says so; nothing is
  merged or overwritten.
- **Keep the remote private.** The notes are whatever your agents wrote.

## 1. A remote

Create an empty private repository on your git host, then add it to the notes
folder and push once by hand. This also checks that authentication works
without a prompt:

```sh
git -C ~/notes remote add origin git@git.example.org:you/notes.git
git -C ~/notes push -u origin HEAD
```

The scheduled job runs without a terminal, so nothing can ask for a password
or a key passphrase. Use an SSH key whose passphrase is in the macOS keychain
(`ssh-add --apple-use-keychain ~/.ssh/id_ed25519`), or an HTTPS remote with
git's `osxkeychain` credential helper.

`ssh-add` loads the key into the agent only until you log out or restart.
So that the job still finds the key after a restart, let `ssh` read the
passphrase from the keychain itself, in `~/.ssh/config`:

```text
Host git.example.org
  UseKeychain yes
  AddKeysToAgent yes
  IdentityFile ~/.ssh/id_ed25519
```

## 2. The script

`~/bin/memctl-push.sh`:

```sh
#!/bin/zsh
set -eu
cd /Users/you/notes
echo "--- $(date -Iseconds)"
git push origin HEAD
```

```sh
chmod +x ~/bin/memctl-push.sh
~/bin/memctl-push.sh
```

The `---` line with the time separates the runs in the log. `set -eu` makes
the script exit non-zero when the push fails.

## 3. The launchd agent

launchd does not expand `~`, so every path in the file is absolute. Replace
`/Users/you` with your home folder.

`~/Library/LaunchAgents/com.example.memctl-push.plist`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>com.example.memctl-push</string>
  <key>ProgramArguments</key><array><string>/Users/you/bin/memctl-push.sh</string></array>
  <key>StartInterval</key><integer>14400</integer>
  <key>EnvironmentVariables</key><dict>
    <key>PATH</key><string>/opt/homebrew/bin:/usr/bin:/bin</string>
  </dict>
  <key>StandardOutPath</key><string>/Users/you/Library/Logs/memctl-push.log</string>
  <key>StandardErrorPath</key><string>/Users/you/Library/Logs/memctl-push.log</string>
</dict></plist>
```

- `StartInterval` is in seconds: 14400 is every 4 hours. Add
  `<key>RunAtLoad</key><true/>` to also push when the agent is loaded, at
  login.
- `PATH` puts Homebrew's git first (`/opt/homebrew/bin` on Apple silicon,
  `/usr/local/bin` on Intel). Without it the job uses the system git in
  `/usr/bin`.
- Both output streams go to one log file, so a failed push leaves its error
  next to the time of the run.

Check the file and load the agent:

```sh
plutil -lint ~/Library/LaunchAgents/com.example.memctl-push.plist
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.example.memctl-push.plist
```

It is loaded again at every login.

## 4. Check it

Run the job now instead of waiting for the interval, then read the log:

```sh
launchctl kickstart -p gui/$(id -u)/com.example.memctl-push
tail ~/Library/Logs/memctl-push.log
```

The log shows the `---` line and git's output (`Everything up-to-date` when
there was nothing new). `launchctl print gui/$(id -u)/com.example.memctl-push`
shows the interval and the `last exit code` of the latest run; a code other
than 0 means the push failed, and the log says why.

## Restore

Clone the remote and point memctl at the clone:

```sh
git clone git@git.example.org:you/notes.git ~/notes
memctl check --root ~/notes
```

memctl builds its index from the files on start, so nothing else needs
restoring.

## Removing it

```sh
launchctl bootout gui/$(id -u)/com.example.memctl-push
rm ~/Library/LaunchAgents/com.example.memctl-push.plist ~/bin/memctl-push.sh
```

The remote and the notes folder stay as they are.
