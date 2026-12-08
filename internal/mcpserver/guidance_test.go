package mcpserver_test

import (
	"crypto/sha256"
	"encoding/json"
	"fmt"
	"strings"
	"testing"
	"unicode/utf8"

	"github.com/agonzaNET/memctl/internal/mcpserver"
	"github.com/agonzaNET/memctl/internal/parse"
)

// Tests for SPEC-0012: the note-format guidance in the server instructions
// and the write tool descriptions.

// baseInstructionLines is how many lines the instructions had before
// SPEC-0012, and baseInstructionsSHA their sha256 (SPEC-0004 R5).
const (
	baseInstructionLines = 5
	baseInstructionsSHA  = "2e76f73ff1e5851eab79db50d53d11a5e952fbe109968749418e1ad89877f995"
)

// writingPart returns the "how to write a note" part of the instructions,
// after checking that the lines before it are the instructions of
// SPEC-0004 R5 unchanged.
func writingPart(t *testing.T, instructions string) string {
	t.Helper()
	lines := strings.Split(instructions, "\n")
	if len(lines) <= baseInstructionLines {
		t.Fatalf("instructions have %d lines, want more than %d", len(lines), baseInstructionLines)
	}
	base := strings.Join(lines[:baseInstructionLines], "\n")
	if got := fmt.Sprintf("%x", sha256.Sum256([]byte(base))); got != baseInstructionsSHA {
		t.Fatalf("the first %d lines of the instructions changed:\n%s", baseInstructionLines, base)
	}
	return strings.Join(lines[baseInstructionLines:], "\n")
}

func TestGuidance_SPEC0012_R1_instructions(t *testing.T) {
	plain := start(t, scopeFiles)
	got := plain.cs.InitializeResult().Instructions
	if got != mcpserver.Instructions {
		t.Fatalf("instructions are not the fixed text:\n%q", got)
	}
	part := writingPart(t, got)
	if !strings.HasPrefix(part, "How to write a note") {
		t.Fatalf("the part after the fixed instructions does not start with the heading line:\n%q", part)
	}

	scoped := startScoped(t, scopeFiles, testScope)
	got = scoped.cs.InitializeResult().Instructions
	want := mcpserver.Instructions + "\n" + mcpserver.ScopePrefix + testScope
	if got != want {
		t.Fatalf("with a scope, instructions\n%q\nwant\n%q", got, want)
	}
}

// writingRules names each rule of SPEC-0012 R2 with phrases the part must hold.
var writingRules = []struct {
	rule    string
	phrases []string
}{
	{"a one subject, summary first", []string{"one note per subject", "one to three sentences"}},
	{"b subject named in each section", []string{"first sentence of each section"}},
	{"c exact identifiers, plain words", []string{"identifiers exactly", "plain words", "whole words only"}},
	{"d no fact only in a table", []string{"not only in a table"}},
	{"e absolute dates", []string{"YYYY-MM-DD"}},
	{"f observations", []string{"## Observations", "- [category] fact", "lower-case category", "above other text"}},
	{"g fact line elsewhere", []string{"- category: fact"}},
	{"h relations", []string{"## Relations", "- relation_type [[folder/File name]]"}},
	{"i links by path", []string{"path without .md", "links_to"}},
	{"j tags", []string{"not as #tag"}},
	{"k frontmatter keys", []string{"note_write sets title, type, tags, created and updated", "note_edit find_replace"}},
	{"l dangling and ambiguous links", []string{"dangling or ambiguous"}},
	{"m conventions note", []string{"scope line names a note with conventions", "read it before you write"}},
}

func TestGuidance_SPEC0012_R2_rules(t *testing.T) {
	part := writingPart(t, mcpserver.Instructions)
	for _, r := range writingRules {
		for _, p := range r.phrases {
			if !strings.Contains(part, p) {
				t.Errorf("rule %s: the part lacks %q", r.rule, p)
			}
		}
	}
}

func TestGuidance_SPEC0012_R5_partSize(t *testing.T) {
	part := writingPart(t, mcpserver.Instructions)
	if n := utf8.RuneCountInString(part); n > 1700 {
		t.Fatalf("the part has %d characters, at most 1700 allowed", n)
	}
}

// noteFormatParagraph returns the line of a description that starts with
// "Note format:" and the index of that line, or fails the test.
func noteFormatParagraph(t *testing.T, name, desc string) (string, int, []string) {
	t.Helper()
	lines := strings.Split(desc, "\n")
	for i, l := range lines {
		if strings.HasPrefix(l, "Note format:") {
			return l, i, lines
		}
	}
	t.Fatalf("%s description has no note-format paragraph:\n%s", name, desc)
	return "", 0, nil
}

// formatRules names the rules of SPEC-0012 R2 that R3 requires in the
// note-format paragraph, with phrases it must hold.
var formatRules = []struct {
	rule    string
	phrases []string
}{
	{"c exact identifiers, plain words", []string{"identifiers exactly", "plain words"}},
	{"e absolute dates", []string{"YYYY-MM-DD"}},
	{"f observations", []string{"## Observations", "- [category] fact", "lower-case category", "above other text"}},
	{"g fact line elsewhere", []string{"- category: fact"}},
	{"h relations", []string{"## Relations", "- relation_type [[folder/File name]]"}},
	{"i links by path", []string{"by path without .md"}},
	{"j tags", []string{"not as #tag"}},
}

func TestGuidance_SPEC0012_R3_writeDescriptions(t *testing.T) {
	e := start(t, scopeFiles)
	tools := listTools(t, e)
	for _, name := range []string{"note_write", "note_edit"} {
		desc := tools[name].Description
		if desc != mcpserver.Descriptions[name] {
			t.Fatalf("%s: listed description is not the fixed text", name)
		}
		para, i, lines := noteFormatParagraph(t, name, desc)
		if i == 0 {
			t.Errorf("%s: the note-format paragraph comes before the sentence on what the tool does", name)
		}
		if i+1 >= len(lines) || !strings.HasPrefix(lines[i+1], "Side effect:") {
			t.Errorf("%s: the note-format paragraph is not directly before the side-effect sentence", name)
		}
		for _, r := range formatRules {
			for _, p := range r.phrases {
				if !strings.Contains(para, p) {
					t.Errorf("%s, rule %s: the paragraph lacks %q", name, r.rule, p)
				}
			}
		}
	}
}

// Before SPEC-0012, with the neutral examples of 2026-12-08: the sha256 of
// each other tool's description, and of each tool's listing without its description (name, input schema, annotations).
var (
	baseDescriptionSHA = map[string]string{
		"context":     "cc9b5e7710f77db9c9ca1a06c7ea0d1261cabe84c33f9c7f7ba849c1e6390122",
		"list":        "951200f63cc6e1e8cd368d3e96a93fbbe80f355326b5140a2caf59021cabb0b1",
		"note_delete": "327f3507ac53c2944c23c16801d094bd29731c84216b1a5ea5adb9f955247f6e",
		"note_move":   "7a5c069c739243e303a6913a6d64db8fb3ec2f0c57f1a6cfc5e31df584eff1ba",
		"note_read":   "77c12fa72ae928193d89a5d38f779fd8b1e293cc0d4639e9d7c70502b441cec4",
		"search":      "a2e72edca6ab83e637f11b0527e8f0bbfe8a45ebbc67756febc1f883e37b017e",
	}
	baseToolSHA = map[string]string{
		"context":     "f71bd9478e8ba3a7b48e4c0765e072fb76809b6e0cb0b1e96666c48333951509",
		"list":        "14a72e62ec1923336c21d7eb724cbf89eccd1602a4da38bb14172c09cdb1b277",
		"note_delete": "89864810af4a4e27e619fb629dabf48a2f5372714cbaa32bd5207a21da96d738",
		"note_edit":   "b3fbf0bc1705287eb130c393ab5e3ea6832426083411484620e5237ed05c7bc0",
		"note_move":   "a3dc9061742bf997bb3c9f90afa0bba2a4f7360893d77537c3ce099941ba0cef",
		"note_read":   "d0732ec2e49ca12be8f045cf098f7d2cebe12ce76726a112a8c66bc0deac6d93",
		"note_write":  "7bad4e25b841974de1c95b56e7deff971cfb302fb2b106e4c992f967e0a80024",
		"search":      "d7fb018246954739bdd754450a38964377746af082324dfa42fa20be784f524e",
	}
)

func TestGuidance_SPEC0012_R4_otherDescriptionsUnchanged(t *testing.T) {
	e := start(t, scopeFiles)
	tools := listTools(t, e)
	for name, want := range baseDescriptionSHA {
		if got := fmt.Sprintf("%x", sha256.Sum256([]byte(tools[name].Description))); got != want {
			t.Errorf("%s description changed:\n%s", name, tools[name].Description)
		}
	}
}

func TestGuidance_SPEC0012_R5_paragraphSize(t *testing.T) {
	for _, name := range []string{"note_write", "note_edit"} {
		para, _, _ := noteFormatParagraph(t, name, mcpserver.Descriptions[name])
		if n := utf8.RuneCountInString(para); n > 600 {
			t.Errorf("%s: the paragraph has %d characters, at most 600 allowed", name, n)
		}
	}
}

func TestGuidance_SPEC0012_R7_schemasAndAnnotationsUnchanged(t *testing.T) {
	e := start(t, scopeFiles)
	tools := listTools(t, e)
	for name, want := range baseToolSHA {
		tool := *tools[name]
		tool.Description = ""
		j, err := json.Marshal(tool)
		if err != nil {
			t.Fatal(err)
		}
		if got := fmt.Sprintf("%x", sha256.Sum256(j)); got != want {
			t.Errorf("%s changed beyond its description:\n%s", name, j)
		}
	}
}

// The line forms the text shows besides its examples.
const (
	formObservation = "- [category] fact"
	formRelation    = "- relation_type [[folder/File name]]"
)

func parseUnder(heading, line string) parse.Note {
	return parse.Parse("example.md", []byte("---\ntitle: Example\n---\n\n"+heading+"\n"+line+"\n"))
}

func TestGuidance_SPEC0012_R6_examplesMatchTheParser(t *testing.T) {
	texts := map[string]string{
		"instructions": mcpserver.Instructions,
		"note_write":   mcpserver.Descriptions["note_write"],
		"note_edit":    mcpserver.Descriptions["note_edit"],
	}
	shows := map[string][]string{
		"instructions": {mcpserver.ExampleObservation, mcpserver.ExampleRelation, mcpserver.ExampleFactLine, formObservation, formRelation},
		"note_write":   {mcpserver.ExampleFactLine, formObservation, formRelation},
		"note_edit":    {mcpserver.ExampleFactLine, formObservation, formRelation},
	}
	for name, lines := range shows {
		for _, l := range lines {
			if !strings.Contains(texts[name], l) {
				t.Errorf("%s does not show %q", name, l)
			}
		}
	}

	observations := []struct{ line, category string }{
		{mcpserver.ExampleObservation, "address"},
		{formObservation, "category"},
	}
	for _, o := range observations {
		n := parseUnder("## Observations", o.line)
		if len(n.Observations) != 1 || n.Observations[0].Category != o.category {
			t.Errorf("%q under ## Observations: observations %+v, want one of category %s", o.line, n.Observations, o.category)
		}
		if n := parseUnder("## Notes", o.line); len(n.Observations) != 0 {
			t.Errorf("%q under ## Notes parsed as an observation: %+v", o.line, n.Observations)
		}
	}

	relations := []struct{ line, typ, target string }{
		{mcpserver.ExampleRelation, "runs_on", "hosts/web-proxy-vm"},
		{formRelation, "relation_type", "folder/File name"},
	}
	for _, r := range relations {
		n := parseUnder("## Relations", r.line)
		if len(n.Relations) != 1 || n.Relations[0].Type != r.typ || n.Relations[0].Target != r.target {
			t.Errorf("%q under ## Relations: relations %+v, want one %s to %s", r.line, n.Relations, r.typ, r.target)
		}
	}

	for _, heading := range []string{"## Observations", "## Notes"} {
		if n := parseUnder(heading, mcpserver.ExampleFactLine); len(n.Observations) != 0 {
			t.Errorf("%q under %s parsed as an observation: %+v", mcpserver.ExampleFactLine, heading, n.Observations)
		}
	}
}
