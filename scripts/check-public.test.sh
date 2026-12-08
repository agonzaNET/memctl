#!/usr/bin/env bash
#
# check-public.test.sh — regression test for check-public.sh (ADR-0031).
#
# Builds a throwaway git repository with a copy of the script and checks what
# it MUST do:
#
#   clean files              reserved addresses, example domains, noreply   → 0
#   private IPv4             an address outside the allowed ranges          → 1
#   go.sum, untracked, binary  not checked                                  → 0
#   e-mail domain            an address outside the allowed domains         → 1
#   private words            .git/info/private-words, case-insensitive,     → 1
#                            comments and blank lines ignored; missing → 0
#   file names               a private word in a tracked path              → 1
#   MEMCTL_PRIVATE_WORDS     another word list file                         → 1
#   --message FILE           the same rules on a commit message; # lines    → 1/0
#                            skipped
#   --cached                 the staged content, not the working tree       → 1
#   bad arguments                                                           → 2
#
# Values that the check would reject are built at run time, so this file
# passes the check itself. Run directly: scripts/check-public.test.sh.

set -u

script_dir=$(cd "$(dirname "$0")" && pwd)
target="$script_dir/check-public.sh"
[ -f "$target" ] || { echo "FAIL: cannot find $target"; exit 1; }

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

tests_run=0
tests_failed=0

check() { # description, condition (evaluated)
	tests_run=$((tests_run + 1))
	if eval "$2"; then
		echo "ok   $1"
	else
		echo "FAIL $1"
		tests_failed=$((tests_failed + 1))
	fi
}

bad_ip="10.$((20 + 1)).0.7"
bad_mail="ann@mail""host.de"
word="Zebra""finch"

r="$tmp/repo"
mkdir -p "$r/scripts"
cp "$target" "$r/scripts/"
git -C "$r" init -q
run() { (cd "$r" && bash scripts/check-public.sh "$@") >"$tmp/out" 2>&1; }

cat > "$r/clean.md" <<CLEAN
Bind to 127.0.0.1 or 0.0.0.0; the proxy is 192.0.2.5, 198.51.100.7 and 203.0.113.51.
Mail ann@example.org, b@sub.example.com, c@example.net, d@users.noreply.github.com
or noreply@anthropic.com. Versions 1.2.3 and 4.2.1-h3 are not addresses.
CLEAN
git -C "$r" add -A
run
check "clean files exit 0" "[ $? -eq 0 ]"

printf 'one\nhost at %s\n' "$bad_ip" > "$r/net.md"
git -C "$r" add net.md
run
check "private IPv4 exit 1" "[ $? -eq 1 ]"
check "private IPv4 names file and line" "grep -q 'net.md:2' '$tmp/out' && grep -q '$bad_ip' '$tmp/out'"
git -C "$r" rm -q --cached net.md && rm "$r/net.md"

printf '%s\n' "$bad_ip" > "$r/go.sum"
printf '%s\n' "$bad_ip" > "$r/untracked.md"
printf 'bin\000%s\n' "$bad_ip" > "$r/blob.bin"
git -C "$r" add go.sum blob.bin
run
check "go.sum, untracked and binary files exit 0" "[ $? -eq 0 ]"
rm "$r/untracked.md"

printf 'write to %s\n' "$bad_mail" > "$r/mail.md"
git -C "$r" add mail.md
run
check "e-mail domain exit 1" "[ $? -eq 1 ] && grep -q 'mail.md:1' '$tmp/out'"
git -C "$r" rm -q --cached mail.md && rm "$r/mail.md"

printf 'about the %s nest\n' "$(echo "$word" | tr '[:lower:]' '[:upper:]')" > "$r/words.md"
git -C "$r" add words.md
run
check "no word list exit 0" "[ $? -eq 0 ]"
printf '# my words\n\n%s\n' "$word" > "$r/.git/info/private-words"
run
check "private word, any case, exit 1" "[ $? -eq 1 ] && grep -q 'words.md:1' '$tmp/out'"
rm "$r/.git/info/private-words"
printf '%s\n' "$word" > "$tmp/list"
MEMCTL_PRIVATE_WORDS="$tmp/list" run
check "MEMCTL_PRIVATE_WORDS exit 1" "[ $? -eq 1 ]"
printf '# only a comment\n\n' > "$r/.git/info/private-words"
run
check "comment-only word list exit 0" "[ $? -eq 0 ]"
printf '%s\n' "$word" > "$r/.git/info/private-words"
git -C "$r" rm -q --cached words.md && rm "$r/words.md"

mkdir -p "$r/icons" && printf 'png' > "$r/icons/$word.txt"
git -C "$r" add icons
run
check "private word in a file name exit 1" "[ $? -eq 1 ] && grep -q 'icons/$word.txt' '$tmp/out'"
git -C "$r" rm -q -r --cached icons && rm -r "$r/icons"

printf 'feat: add the %s notes\n' "$word" > "$tmp/msg"
run --message "$tmp/msg"
check "--message with a private word exit 1" "[ $? -eq 1 ]"
printf 'fix: host %s\n' "$bad_ip" > "$tmp/msg"
run --message "$tmp/msg"
check "--message with a private IPv4 exit 1" "[ $? -eq 1 ]"
printf 'fix: tidy\n\nCo-Authored-By: A <noreply@anthropic.com>\n# %s\n' "$word" > "$tmp/msg"
run --message "$tmp/msg"
check "--message clean, comment lines skipped, exit 0" "[ $? -eq 0 ]"

printf 'host %s\n' "$bad_ip" > "$r/staged.md"
git -C "$r" add staged.md
printf 'host 192.0.2.1\n' > "$r/staged.md"
run
check "working tree clean exit 0" "[ $? -eq 0 ]"
run --cached
check "--cached checks the staged content, exit 1" "[ $? -eq 1 ]"

for args in "--message" "--message $tmp/none" "--bogus"; do
	# shellcheck disable=SC2086
	run $args
	check "bad arguments '$args' exit 2" "[ $? -eq 2 ]"
done

echo "$tests_run tests, $tests_failed failed"
[ "$tests_failed" -eq 0 ]
