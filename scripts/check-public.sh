#!/usr/bin/env bash
#
# check-public.sh — keep personal and employer data out of this public
# repository (ADR-0031).
#
#   scripts/check-public.sh               the tracked files, as in the working tree
#   scripts/check-public.sh --cached      the tracked files, as staged
#   scripts/check-public.sh --message F   a commit message (lines starting with # skipped)
#
# Fails, naming file and line, on:
#
#   - an IPv4 address other than 0.0.0.0, 127.0.0.0/8 and the documentation
#     ranges 192.0.2.0/24, 198.51.100.0/24 and 203.0.113.0/24 (RFC 5737);
#   - an e-mail address whose domain is not example.org, example.com or
#     example.net (or below them, RFC 2606), localhost or
#     users.noreply.github.com, unless its local part is noreply;
#   - a match of the private word list, in the text or the path of a tracked
#     file or in the message: one case-insensitive extended regular
#     expression per line, # comments and blank lines ignored, read from
#     $MEMCTL_PRIVATE_WORDS or else .git/info/private-words. git never commits
#     that file; without it only the rules above run.
#
# Text files only; go.sum is skipped. Exit 0 when clean, 1 on a finding, 2 on
# bad arguments. `make hooks` runs it before each commit and on each message.

set -euo pipefail

mode=tree
msg=
case $# in
0) ;;
1) [ "$1" = --cached ] && mode=cached || mode=bad ;;
2) [ "$1" = --message ] && [ -f "$2" ] && { mode=message; msg=$(cd "$(dirname "$2")" && pwd)/$(basename "$2"); } || mode=bad ;;
*) mode=bad ;;
esac
if [ "$mode" = bad ]; then
	echo "usage: check-public.sh [--cached | --message FILE]" >&2
	exit 2
fi

repo=$(cd "$(dirname "$0")/.." && pwd)
cd "$repo"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

ip_re='[0-9]{1,3}(\.[0-9]{1,3}){3}'
mail_re='[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'

# grep_in PATTERN-ARGS...: "file:line:match" lines from the tracked files, or
# "message:line:match" from the message.
grep_in() {
	case $mode in
	tree) git grep -I -n -o "$@" -- ':!go.sum' || true ;;
	cached) git grep --cached -I -n -o "$@" -- ':!go.sum' || true ;;
	message)
		grep -v '^#' "$msg" | grep -n -o "$@" | sed 's/^/message:/' || true
		;;
	esac
}

# The private word list, without comments and blank lines.
list=${MEMCTL_PRIVATE_WORDS:-$(git rev-parse --git-path info/private-words)}
words="$work/words"
: > "$words"
if [ -f "$list" ]; then
	grep -v -e '^[[:space:]]*#' -e '^[[:space:]]*$' "$list" > "$words" || true
fi

{
	grep_in -E "$ip_re" | awk -F: '{
		ip = $NF; split(ip, o, ".")
		ok = (ip == "0.0.0.0") || (o[1] == 127) ||
		     (o[1] == 192 && o[2] == 0 && o[3] == 2) ||
		     (o[1] == 198 && o[2] == 51 && o[3] == 100) ||
		     (o[1] == 203 && o[2] == 0 && o[3] == 113)
		if (!ok) print "check-public: " $0 "  (IPv4 address outside the documentation ranges)"
	}'
	grep_in -E "$mail_re" | awk -F: '{
		addr = tolower($NF); at = index(addr, "@")
		local = substr(addr, 1, at - 1); dom = substr(addr, at + 1)
		ok = (local == "noreply") || dom == "localhost" || dom == "users.noreply.github.com" ||
		     dom ~ /(^|\.)example\.(org|com|net)$/
		if (!ok) print "check-public: " $0 "  (e-mail domain outside the example domains)"
	}'
	if [ -s "$words" ]; then
		grep_in -i -E -f "$words" | sed 's/^/check-public: /; s/$/  (private word list)/'
		if [ "$mode" != message ]; then
			{ if [ "$mode" = cached ]; then git ls-files --cached; else git ls-files; fi; } |
				grep -i -E -f "$words" | sed 's/^/check-public: /; s/$/  (private word list, file name)/' || true
		fi
	fi
} > "$work/findings"

if [ -s "$work/findings" ]; then
	cat "$work/findings" >&2
	echo "check-public: FAIL ($(wc -l < "$work/findings" | tr -d ' ') findings; see ADR-0031)" >&2
	exit 1
fi
echo "check-public: PASS"
