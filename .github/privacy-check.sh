#!/usr/bin/env bash
#
# privacy-check.sh: refuse text that would leak the maintainer's private
# setup into this public repo.
#
#   privacy-check.sh <label> < text
#
# Reads text on stdin and exits 1 if any line holds a machine path, a Claude
# Code session link, a personal email address, a credential, or one of the
# maintainer's private names. Exits 0 otherwise. <label> names the source in
# the report, such as a file path or "pull request body".
#
# The private names come from PRIVATE_PATTERNS, one extended regular expression
# per line, matched without regard to case. In CI that is a repository secret,
# because listing those names in a public file would publish them.
#
# The report gives the label, the line number and which rule matched, never
# the text: Actions logs on a public repo are public, so echoing a match would
# leak it a second time. A private pattern is named by its number only.

set -uo pipefail

label=${1:-stdin}
found=0

report() { echo "$label:$1: $2" >&2; found=1; }

# Generic rules, safe to publish. Each is "name<TAB>regex".
# The home-path rule needs the path to start a word, so a test fixture built
# on a variable ($WORK followed by a home folder) passes while a real home
# folder path, quoted or bare, does not. No example is spelled out here,
# because this file is scanned too.
TAB=$(printf '\t')
RULES="home path${TAB}(^|[[:space:]\"'\`(=:<>])/(home|Users)/[A-Za-z0-9._-]+/
Claude Code session link${TAB}claude\\.ai/code/session_
GitHub token${TAB}(ghp|gho|ghu|ghs|ghr)_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}
Anthropic API key${TAB}sk-ant-[A-Za-z0-9_-]{10,}
AWS access key id${TAB}AKIA[0-9A-Z]{16}
private key block${TAB}-----BEGIN [A-Z ]*PRIVATE KEY-----"

# Addresses that identify no one: GitHub's and Anthropic's no-reply addresses,
# Dependabot's sign-off, and the reserved example domains.
EMAIL='[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'
EMAIL_OK='@users\.noreply\.github\.com$|^noreply@github\.com$|^noreply@anthropic\.com$|^support@github\.com$|@example\.(com|org|net)$'

text=$(cat)

while IFS="$TAB" read -r name re; do
  [ -n "$re" ] || continue
  while IFS=: read -r n _; do
    [ -n "$n" ] && report "$n" "$name"
  done < <(printf '%s\n' "$text" | grep -nE -- "$re" || true)
done <<< "$RULES"

n=0
while IFS= read -r line; do
  n=$((n + 1))
  for addr in $(printf '%s\n' "$line" | grep -oE -- "$EMAIL" || true); do
    printf '%s\n' "$addr" | grep -qiE -- "$EMAIL_OK" || report "$n" "email address"
  done
done <<< "$text"

i=0
while IFS= read -r re; do
  i=$((i + 1))
  # A blank line would match every line of text, so it is skipped, not obeyed.
  [ -n "$re" ] || continue
  while IFS=: read -r n _; do
    [ -n "$n" ] && report "$n" "private pattern $i"
  done < <(printf '%s\n' "$text" | grep -niE -- "$re" || true)
done <<< "${PRIVATE_PATTERNS:-}"

exit "$found"
