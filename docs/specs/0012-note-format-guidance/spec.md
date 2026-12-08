# SPEC-0012 - Note-format guidance in the server instructions and the write tool descriptions

## Status

Implemented

<!--
Status values: Draft | Accepted | Implemented | Superseded by SPEC-NNNN | Deprecated
Lifecycle: Draft (under review) → Accepted (approved; the code may be built,
but at least one acceptance criterion, for example a live test, is still
open) → Implemented (shipped; code satisfies this spec and all acceptance
criteria are ticked). Superseded by SPEC-NNNN and Deprecated are terminal.
Governing ADRs: list the ADR(s) that justify the decisions in this spec.
-->

**Governing ADRs:** ADR-0002, ADR-0005, ADR-0013, ADR-0025, ADR-0026

## Purpose

Tell every agent that uses `memctl`, on every client and with no skill
installed, how to write a note that memctl parses and search finds: the note
format (observations, relations, path links, tags) and the rules for findable
notes (ADR-0026). The conventions of one notes root stay in a note there,
which the person names in the instance's scope line (ADR-0025).

## Scope

**In scope**

- `internal/mcpserver/tools.go`: a "how to write a note" part added to the
  fixed server instructions, and one note-format paragraph added to the
  `note_write` and `note_edit` descriptions.
- Tests that check the text's content, its size, and that its example lines
  match the parser (SPEC-0001).
- `README.md`: the same rules in "Notes", and how to name a conventions note
  in the scope line.

**Out of scope**

- A `--guide` flag, and write protection of a conventions note (ADR-0026,
  alternatives; deferred).
- Reporting format problems in write results; `memctl check` keeps reporting
  them (SPEC-0005).
- Validating or rejecting a note that breaks the rules: reads stay lenient
  (design D2).
- The descriptions of the six other tools, and the scope line (SPEC-0011).
- Any change to the parser, the index, search or the write tools' behaviour.

## Inputs

None new: no flag, no environment variable, no tool argument.

## Outputs

**Server instructions.** The fixed instructions of SPEC-0004 R5, a line
break, then this part (wording settled in review; the requirements below are
what the tests check):

```text
How to write a note so that search finds it and agents can use it:
Write one note per subject, and open its body with one to three sentences that say what it covers. Name the subject again in the first sentence of each section.
Write identifiers exactly as they are (hostnames, IP addresses, ticket and decision IDs, paths, commands), together with the plain words a person would search for: search matches whole words only. State each fact in a sentence or a fact line, not only in a table, image or code block. Write dates as YYYY-MM-DD, never as "yesterday" or "last week".
Put the key facts in one ## Observations section near the end, one per line as - [category] fact with a lower-case category, for example - [address] The web proxy has the IP address 192.0.2.5. Search ranks these lines above other text. In any other section such a line is plain text, so write a fact line there as - category: fact.
Put links to related notes in a ## Relations section after it, one per line as - relation_type [[folder/File name]], for example - runs_on [[hosts/web-proxy-vm]]. Link to a note by its path without .md, also in other text, where a link counts as links_to. Put tags in the note's tags, not as #tag in the text.
note_write sets title, type, tags, created and updated; add other frontmatter keys, such as aliases, right after with note_edit find_replace on a frontmatter line. Before you finish, fix every link that a write reports as dangling or ambiguous.
When the scope line names a note with conventions for this memory, read it before you write; its conventions add to these rules.
```

With a scope, the scope line still follows last (SPEC-0011 R5).

**`note_write` and `note_edit` descriptions.** One paragraph, placed after the
sentences on when and how to use the tool and before the side-effect
sentence:

```text
Note format: put key facts in one ## Observations section near the end, one per line as - [category] fact with a lower-case category; search ranks them above other text, and in any other section such a line is plain text, so write - category: fact there. Put links to related notes in a ## Relations section after it, one per line as - relation_type [[folder/File name]]. Link to notes by path without .md. Put tags in tags, not as #tag in the text. Write identifiers exactly, with the plain words people search for, and dates as YYYY-MM-DD.
```

With a scope, the scope line still ends each description (SPEC-0011 R6).

## Behaviour & Requirements

### Server instructions

- **R1** — The server instructions MUST be the fixed instructions of SPEC-0004
  R5, a line break, then the "how to write a note" part; with a scope, the
  scope line MUST still come last (SPEC-0011 R5).
- **R2** — The "how to write a note" part MUST state each of these rules:
  (a) one note per subject, with a body that opens with one to three
  sentences on what it covers; (b) the subject named in the first sentence of
  each section; (c) identifiers written exactly, with the plain words people
  search for, because search matches whole words only; (d) no fact only in a
  table, image or code block; (e) dates as `YYYY-MM-DD`, not relative;
  (f) key facts as `- [category] fact` lines with a lower-case category in one
  `## Observations` section, ranked above other text; (g) a fact line outside
  `## Observations` written as `- category: fact`; (h) relations as
  `- relation_type [[folder/File name]]` in a `## Relations` section;
  (i) links by path without `.md`, also in other text, where they count as
  `links_to`; (j) tags in the tags list, not as `#tag`; (k) `note_write` sets
  title, type, tags, created and updated, and other frontmatter keys are added
  with `note_edit` `find_replace`; (l) links a write reports as dangling or
  ambiguous are fixed; (m) a conventions note named in the scope line is read
  before writing.

### Write tool descriptions

- **R3** — The `note_write` and `note_edit` descriptions MUST each contain the
  note-format paragraph, after the sentences on when and how to use the tool
  and before the side-effect sentence. It MUST state rules (c), (e), (f),
  (g), (h), (i) and (j) of R2.
- **R4** — The descriptions of `note_read`, `search`, `context`, `list`,
  `note_move` and `note_delete` MUST NOT change.

### Size and consistency

- **R5** — The "how to write a note" part MUST NOT exceed 1,700 characters and
  the note-format paragraph MUST NOT exceed 600 characters (Unicode code
  points, line breaks counted).
- **R6** — Every example line in the text MUST match the parser (SPEC-0001):
  an example `- [category] fact` line under `## Observations` MUST parse as an
  observation with that category, the same line under another heading MUST
  NOT; an example relation line under `## Relations` MUST parse as a relation
  of that type to that target; a `- category: fact` line MUST NOT parse as an
  observation in any section.
- **R7** — The change MUST NOT alter any tool's name, input schema,
  annotations, results, error codes, or any log line.
- **R8** — All added text MUST sit between the agent-facing markers in
  `internal/mcpserver/tools.go` and pass check 5 of `scripts/check-docs.sh`
  (ADR-0013).

### README

- **R9** — `README.md` "Notes" MUST state the rules of R2 (a) to (j), and
  "Several notes folders" MUST show how to name a conventions note in the
  scope line.

## Error handling

None new: the text adds no tool behaviour, input or error code.

## Acceptance criteria — "Done looks like"

- [x] **R1** — An SDK client session sees the instructions as the fixed
  instructions + line break + the part; with a scope, the scope line is last.
- [x] **R2** — A test checks the part for one phrase per rule (a) to (m).
- [x] **R3** — `tools/list` shows both write descriptions with the paragraph
  between the usage sentences and the side-effect sentence; a test checks the
  phrases of (c), (e), (f), (g), (h), (i), (j) in each.
- [x] **R4** — The six other descriptions equal their constants from before
  this change.
- [x] **R5** — A test measures both texts against the limits.
- [x] **R6** — A test extracts the example lines from the text, builds notes
  from them and parses them with `internal/parse`, with the results above.
- [x] **R7** — Schemas, annotations, and the results and log lines of one
  read and one write call are unchanged.
- [x] **R8** — `scripts/check-docs.sh` passes.
- [x] **R9** — README review: rules (a) to (j) in "Notes", a scope line
  example naming a conventions note.
- [x] **Live** — In a fresh notes root, a Claude Code session with no
  authoring skill writes three notes about related systems (asked only for
  the facts, not the format); `memctl check` reports no observation or
  relation line outside its section and no ambiguous link, and each note has
  observations and path links. A Claude session bridged to the desktop shows
  the paragraph in the `note_write` description.

Verified on 2026-12-08 (T5): `make verify` passes; tests
`TestGuidance_SPEC0012_R1` to `R7` in `internal/mcpserver/guidance_test.go`
prove R1 to R8, and a broken example line makes the R6 test fail. Sample
run: `memctl mcp` over a scratch root with a scope answered `initialize`
with the fixed instructions, the part and the scope line last, and
`tools/list` with the paragraph directly before `Side effect:` in
`note_write` and `note_edit`. The Live box is open for the maintainer's
check.

Pre-check on 2026-12-08, not a substitute for the Live box: two fresh agents
with no skill got the same dictated facts about three related systems and
wrote them through a script that speaks MCP over stdio to `memctl mcp` (the
script, not a Claude client, passed the instructions on). With this change:
5 notes, 24 observations, 5 `## Observations` and 5 `## Relations`
sections, only path links, and `memctl check` clean. With v0.4.1: 5 notes,
no observations, no relation sections, and two `relation_outside_section`
warnings; that agent reported that the tool text never said how to write a
typed relation. Top search hits for four sample questions were the same on
both five-note roots.

Live check, 2026-12-08, by the maintainer: the extensions `journal` and
`work`, built from this change as `0.5.0-dev.1`, were installed in
Claude Desktop (`memctl version` printed `memctl 0.5.0-dev.1`), and a new
Claude chat linked to the desktop through the remote-devices bridge quoted
both `note_write` descriptions with the line `Note format:` as their fifth
line. At the maintainer's call, the pre-check above stands for the Claude
Code half of the Live box. A first install of bundles versioned
`0.4.1-9-g8814cb6` kept the old binary, probably because that version
sorts below `0.4.1` under semver (not confirmed in Claude Desktop); left
open until it happens again.

## References

- ADR-0026 (note format in the tool text), ADR-0025 (scope line), ADR-0013
  (agent-first tool text).
- SPEC-0001 (parser), SPEC-0004 R5 and R13 (instructions, tool text),
  SPEC-0007 (write tool descriptions), SPEC-0011 R5 and R6 (scope line).
- Design "Note format v1", D2, D23.
