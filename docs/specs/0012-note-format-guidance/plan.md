# Plan — SPEC-0012 Note-format guidance in the tool text

Spec plan for [SPEC-0012](spec.md) (Accepted on 2026-12-07, R1–R9), governed
by ADR-0026. It stands alone, so it is a spec plan, not a stage plan
(ADR-0018). No requirement is deferred.

Exit: every requirement has a passing test that names it (`SPEC0012_Rn`),
or for R9 a README review, `make verify` is green, and the maintainer's live
check (acceptance criterion Live) passes; then the spec is `Implemented`.
The release is decided separately.

## File map

| File | Change | Why |
|---|---|---|
| `internal/mcpserver/tools.go` | modify | Between the agent-facing markers: the "how to write a note" part appended to `instructions`; a `noteFormat` constant inserted into `descNoteWrite` and `descNoteEdit` before their side-effect sentence; the example lines as constants (`exampleObservation`, `exampleRelation`, `exampleFactLine`) that the text is built from, so the test parses the same strings the agent reads (R1–R3, R5, R6, R8) |
| `internal/mcpserver/export_test.go` | modify | Export `WritingPart`, `NoteFormat` and the three example constants to the external tests |
| `internal/mcpserver/guidance_test.go` | create | `SPEC0012_R1`–`R7`: instructions over an in-memory SDK client, with and without a scope; one phrase per rule (a)–(m) in the part and (c), (e)–(j) in each write description; paragraph position; sha256 of the six other descriptions, the eight schemas and the annotations equal to their values at the commit before this change; size limits in code points; example lines through `internal/parse` (SPEC-0001) |
| `README.md` | modify | "Notes": rules (a)–(j); "Several notes folders": a scope line that names a conventions note (R9) |
| `CHANGELOG.md` | modify | `[Unreleased]` → `Changed`: the instructions and the `note_write` and `note_edit` descriptions explain the note format and how to write findable notes |
| `docs/specs/0004-mcp-read-tools/spec.md` | modify | Amendment note: R5's instructions gain the "how to write a note" part (SPEC-0012 R1, R2) |
| `docs/specs/0007-write-tools/spec.md` | modify | Amendment note: the write descriptions gain the note-format paragraph (SPEC-0012 R3) |
| `docs/specs/0012-note-format-guidance/spec.md`, `docs/specs/README.md` | modify | Acceptance boxes; `Implemented` after the live check |

No new module and no new import outside the test: `internal/parse` is
already a dependency of the note service, and the test imports it only to
check the examples. `scripts/check-docs.sh` check 5 needs no change: it scans
the new constants because they sit between the markers.

## Dependency order

```
T1 → T2            (both edit tools.go; the paragraph repeats rules of the part)
T1, T2 → T3        (the examples live in both texts)
T1, T2, T3 → T4 → T5 → T6
```

## Tasks

Each task: test first, named `SPEC0012_Rn`; see it fail; commit the failing
test; implement; full suite green; commit (`feat(tools): … (spec: SPEC-0012)`).

- [x] **T1 — "How to write a note" in the server instructions (R1, R2, R5,
  R8).** Test: an in-memory client sees the instructions as the fixed text of
  SPEC-0004 R5 + `\n` + the part, and with a scope the scope line last; the
  part holds one phrase per rule (a)–(m); it is at most 1,700 code points.
  Before the change, record the sha256 of the current `instructions` constant
  in the test, so R1 proves the old text is kept as the prefix.
  `scripts/check-docs.sh` passes.
- [x] **T2 — Note-format paragraph in `note_write` and `note_edit` (R3, R4,
  R5, R7, R8).** Test: both descriptions contain the paragraph, after the
  usage sentences and directly before the line that starts with
  `Side effect:`; each holds the phrases of (c), (e)–(j); the paragraph is at
  most 600 code points; the six other descriptions, all eight input schemas
  and all annotations have the sha256 recorded at the commit before T1. The
  existing description tests (error codes named, SPEC-0011 R6–R8) stay green.
- [x] **T3 — Examples match the parser (R6).** Test: a note with
  `## Observations` holding `exampleObservation` parses one observation of
  category `address`; the same line under `## Notes` parses none; a note
  with `## Relations` holding `exampleRelation` parses one `runs_on`
  relation to `hosts/web-proxy-vm`; `exampleFactLine` parses no observation
  under either heading. The test fails if the text does not contain each
  example constant.
- [x] **T4 — Docs (R9).** README "Notes" and "Several notes folders";
  CHANGELOG `[Unreleased]`; amendment notes in SPEC-0004 and SPEC-0007.
  `scripts/check-docs.sh` passes.
- [x] **T5 — Verify.** `make verify` (tests, vet, gofmt, check-docs, script
  tests); a sample run: `memctl mcp --root <scratch>` answers `initialize`
  with the part and `tools/list` with the paragraph in both write
  descriptions; acceptance boxes R1–R9 ticked against the tests and the
  review that prove them.
- [x] **T6 — Live check (maintainer) and close (Live).** In a fresh notes
  root, a Claude Code session with no authoring skill writes three notes about
  related systems, asked only for the facts; `memctl check` reports no
  observation or relation line outside its section and no ambiguous link, and
  each note has observations and path links. A Claude session bridged to the
  desktop shows the paragraph in the `note_write` description. Then tick
  Live, set SPEC-0012 `Implemented`, update the index.

## Definition of done

- `make verify` passes; output pasted as evidence.
- Every requirement R1–R8 has a passing test named `SPEC0012_Rn`; R9 is
  ticked against the README.
- Every acceptance box in the spec is ticked against a test, the README or
  the live check.
- `CHANGELOG.md` has the `[Unreleased]` entry; SPEC-0004 and SPEC-0007 carry
  their amendment notes; the index matches every status.
