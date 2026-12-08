# ADR-0026 - State the note format and how to write findable notes in the server instructions and the write tool descriptions (amends ADR-0013)

## Status

Accepted

**Area:** Tools

## Context

The server instructions and the tool descriptions tell the agent how to call
the tools, but not how to write a note that memctl reads well. The parser
reads observations (`- [category] fact`) only under `## Observations` and
relations (`- type [[Target]]`) only under `## Relations` (design, "Note
format v1"); search ranks observations above body text and matches whole
words only (SPEC-0002); a link by title breaks when a second note takes the
same title, a link by path does not (D23). An agent that does not know this
writes observation lines in any section, links by title and puts tags inline,
and the result is a note that search ranks low and `memctl check` reports.

Today these rules reach the agent only through a Claude skill per instance,
which the person who runs the instance writes and installs. A review of two
such skills, for two instances, on 2026-12-07 sorted their rules into four
groups:

- rules the tool text already states (the `expected_sha` flow, file names
  from titles, `append` adds at the end of the file, whole-word search);
- general rules of the note format and of notes written for search, which
  hold for every notes root and which both skills repeat;
- conventions of one instance (folders and types, categories, relation types,
  ID schemes, workflows), which one instance already keeps in a note,
  `reference/conventions`;
- rules that are out of date.

A skill reaches only the clients that have it: not Claude Code without the
skill installed, not claude.ai through agentgateway unless the account has it,
and every new instance needs another skill that repeats the general rules.
One of the two instances worked around this with a scope line that
named its skill.

Two channels reach the agent from the server (ADR-0025): the server
instructions, which a Claude session bridged to the desktop was observed not
to receive, and the tool descriptions, which every client shows.

## Decision

We will add the general rules to the fixed agent-facing text in
`internal/mcpserver/tools.go`, in two parts:

- **Server instructions** gain a part on how to write notes: one subject per
  note with a short summary first, the subject named in each section, exact
  identifiers with the plain words people search for, no fact only in a table
  or code block, dates as `YYYY-MM-DD`; the `## Observations` and
  `## Relations` sections and their line forms, `- category: fact` outside
  `## Observations`, links by path, tags in the tags list; that `note_write`
  sets five frontmatter keys and other keys are added with `note_edit`; that
  dangling and ambiguous links a write reports are fixed; and that when the
  scope line names a conventions note, the agent reads it before writing.
- **`note_write` and `note_edit` descriptions** gain one short note-format
  paragraph with the line forms, links by path, tags and the identifier and
  date rules, so the agent sees them where it writes, also when its client
  drops the server instructions.

Each part has a character budget that a test enforces, so the text cannot grow
unnoticed. The conventions of one instance stay in a note in its notes root;
the person names that note in the instance's scope line (ADR-0025), for
example `… Read reference/conventions before writing.` memctl gains
no flag for it now.

This amends ADR-0013: for the write tools, "when to use it" (step 2 of
`docs/agents/tools.md`, "Authoring the tool text") also covers the note
format.

## Alternatives Considered

| Alternative | Reason not chosen |
|---|---|
| Keep one skill per instance | Reaches only clients that have the skill; each new instance repeats the general rules; skill and conventions note drift apart. |
| Server instructions only | Cheapest, but the bridged session never receives them. |
| The note-format paragraph in all eight descriptions | The read tools do not write notes; about 140 tokens each for nothing. |
| A `--guide PATH` flag that points at a conventions note and makes the write tools refuse to change it | Protects the conventions from an agent that rewrites them, but the scope line already carries the pointer without code; deferred until an agent is seen to rewrite the guide or ignore the pointer. |
| The guide note's content inlined into the server instructions | About 3k tokens per session for a typical conventions note, stale after an edit, and not received by the bridged session. |
| Report format problems (an observation line outside `## Observations`) in write results, as dangling links are | Complements this decision rather than replacing it: the agent learns the rule only after breaking it. A possible later change. |
| An MCP prompt or resource with the rules | The agent or person has to ask for it; a description is read without a call. |

## Consequences

- **Positive:** Every client that lists the tools learns the note format,
  with no skill installed; a new instance needs no skill for the general rules.
- **Positive:** The per-instance skills shrink to the instance's conventions,
  which live in a note in the notes root and are versioned with the notes.
- **Negative:** Every session pays for the text, also when the agent only
  reads: about 1,600 characters in the instructions and 600 in each of two
  descriptions, roughly 600 tokens per instance.
- **Negative:** Rules in tool text are guidance; an agent can still break
  them. `memctl check` still reports observation and relation lines outside
  their sections.
- **Risk / Note:** The conventions note named in the scope line is ordinary
  note text: any agent that writes notes can change it, and its content is
  reference data (ADR-0013). Revisit with the `--guide` alternative if that
  becomes a problem.
- **Note:** The text must match the parser: the line forms it shows are
  tested against `internal/parse`.

## References

- Design "Note format v1", D2, D19, D23.
- ADR-0013 (agent-first tool text), ADR-0025 (scope line).
- SPEC-0012 (note-format guidance in the tool text).
