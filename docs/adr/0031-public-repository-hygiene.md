# ADR-0031 - Keep the public repository free of personal and employer data, with a check before every commit

## Status

Accepted

**Area:** Methodology

## Context

memctl was developed by one maintainer against their own notes roots, and
the repository is public. Live-check records quoted real notes, and tests,
specs and tool text reused real host names, internal IP addresses, ticket
IDs, firmware versions, instance names and personal deployment details. None
of it was secret on its own; together it described a real network. No rule
said where examples come from, and nothing checked.

The repository was rebuilt without history on 2026-12-08. This ADR keeps it
clean from then on.

## Decision

> We will write every committed example from invented or reserved values, and
> check each commit for leaks with one script, part of `make verify`, that
> combines generic rules in the repository with a private word list that
> never enters it.

- **Examples.** IPv4 addresses come from the documentation ranges
  (192.0.2.0/24, 198.51.100.0/24, 203.0.113.0/24, RFC 5737) or are `0.0.0.0`
  and 127.0.0.0/8. Domains and e-mail addresses use `example.org`,
  `example.com` or `example.net` (RFC 2606), `localhost`, or the GitHub
  noreply domain. Instance names are generic (`memctl`, `work`, `personal`,
  `notes`). Host names, ticket and decision IDs, product versions, people,
  employers and paths are invented. The person who runs memctl is "the
  maintainer" or "the person", not a name.
- **Live checks on real notes.** A record of a check run on a real notes root
  says what was checked and the result, with counts and memctl's own output
  only: no note content, titles, paths, host names or addresses from that
  root. A check that needs to show note text runs on a fixture root.
- **`scripts/check-public.sh`** fails, naming file and line, when a tracked
  file (except `go.sum`) holds an IPv4 address or an e-mail domain outside
  the lists above, or matches any pattern of the private word list; a tracked
  path that matches a private word fails as well.
- **Private word list.** One case-insensitive extended regular expression per
  line, `#` comments allowed, read from `MEMCTL_PRIVATE_WORDS` or, by default,
  `.git/info/private-words`: a file of the clone that git never commits. When
  it is missing, only the generic rules run, so CI and other clones pass.
- **Commit messages.** `scripts/check-public.sh --message FILE` checks a
  commit message against the same rules. `make hooks` installs a
  `pre-commit` hook (the tracked files) and a `commit-msg` hook (the message)
  into `.git/hooks/`; installing them is each clone's own choice.
- `make verify` runs the check, and `scripts/check-public.test.sh` tests it
  with fixtures, as for `check-docs.sh`.
- `CLAUDE.md` and `docs/agents/workflow.md` state the rule for agents.

## Alternatives Considered

| Alternative | Reason not chosen |
|---|---|
| A word list committed to the repository | The list itself would publish the words it protects. |
| Review by eye before each push | It is what failed: the leaks came in through many small, plausible examples. |
| A secret scanner (gitleaks and similar) | Finds credentials, not host names, internal addresses or instance names. |
| Check only in a pre-commit hook | A hook is per clone and optional; `make verify` runs everywhere the gate runs. |

## Consequences

- **Positive:** Generic leaks (internal addresses, real e-mail domains) fail
  the build in every clone and in CI.
- **Positive:** Personal and employer words are caught on the maintainer's
  machine without being written into the repository.
- **Negative:** Examples cannot use realistic private addresses (the RFC 1918
  ranges); a test that needs one builds it at run time.
- **Negative:** The private list protects only the clone that has it.
- **Risk / Note:** A pattern list never catches everything; the example rule
  and review stay the first line of defence.

## References

- RFC 5737 (IPv4 documentation addresses), RFC 2606 (reserved domains).
- ADR-0012 (build targets), ADR-0004 (workflow).
