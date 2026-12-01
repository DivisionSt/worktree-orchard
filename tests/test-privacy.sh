#!/usr/bin/env bash
#
# Tests for .github/privacy-check.sh, the scan that keeps machine paths, session
# links, personal addresses, credentials and the maintainer's private names out
# of this public repo, its commits, and its issue and pull request text.
#
#   bash tests/test-privacy.sh .github/privacy-check.sh

set -uo pipefail

SRC="${1:-}"
[ -f "$SRC" ] || { printf 'usage: %s <path-to-privacy-check.sh>\n' "$0" >&2; exit 2; }

pass=0; fail=0
ok()  { printf 'ok    %s\n' "$1"; pass=$((pass + 1)); }
bad() { printf 'FAIL  %s\n      %s\n' "$1" "$2"; fail=$((fail + 1)); }

# scan TEXT [PATTERNS]: runs the check on TEXT, leaving output in $out and the
# exit status in $rc.
scan() {
  out=$(printf '%s\n' "$1" | PRIVATE_PATTERNS="${2:-}" bash "$SRC" "sample" 2>&1); rc=$?
}
flags() { scan "$2" "${3:-}"; [ "$rc" = 1 ] && ok "$1" || bad "$1" "exit $rc: $out"; }
passes() { scan "$2" "${3:-}"; [ "$rc" = 0 ] && ok "$1" || bad "$1" "exit $rc: $out"; }

# === what it catches ==========================================================
flags "a Linux home path" 'run it from /home/alice/code/thing'
flags "a macOS home path" 'see `/Users/alice/notes`'
flags "a home path at the start of a line" '/home/alice/x'
flags "a Claude Code session link" 'https://claude.ai/code/session_01ABCdef'
flags "a personal email address" 'mail me at someone@gmail.com'
flags "a GitHub token" 'token ghp_abcdefghijklmnopqrstuvwxyz0123456789'
flags "a fine-grained GitHub token" 'github_pat_11ABCDEFG0123456789_abcdefghij'
flags "an Anthropic API key" 'sk-ant-api03-abcdefghijklmnop'
flags "an AWS access key id" 'AKIAABCDEFGHIJKLMNOP'
flags "a private key block" '-----BEGIN OPENSSH PRIVATE KEY-----'
flags "a private pattern from the secret" 'the zeta-ops script did it' 'zeta-ops'
flags "any one of several private patterns" 'ran on the quiet box' "$(printf 'zeta-ops\nquiet box')"
flags "private patterns ignore case" 'The Quiet Box' 'quiet box'

# === what it leaves alone =====================================================
passes "a test fixture path built on a variable" 'mkdir -p "$WORK/home/emdash/worktrees"'
# shellcheck disable=SC2088  # the literal tilde is the sample under test
passes "a home path written with a tilde" '~/.config/worktree-orchard/config'
passes "a GitHub no-reply address" 'Co-Authored-By: Someone <123+someone@users.noreply.github.com>'
passes "Claude's no-reply address" 'Co-Authored-By: Claude <noreply@anthropic.com>'
passes "Dependabot's sign-off" 'Signed-off-by: dependabot[bot] <support@github.com>'
passes "an example.com address" 'git config user.email test@example.com'
passes "the Claude Code product link" '[Claude Code](https://claude.com/claude-code)'
passes "ordinary text with no secret set" 'tear down the worktree called scratch'
passes "a blank line in the secret matches nothing" 'ordinary text' "$(printf 'zeta-ops\n\n')"

# === what it reports ==========================================================
# The logs of a public repo's Actions runs are public, so a report that
# repeated the match would publish the very thing it caught.
scan 'line one
the zeta-ops script' 'zeta-ops'
case "$out" in *zeta*) bad "never prints the matched text" "$out" ;; *) ok "never prints the matched text" ;; esac
case "$out" in *"sample:2"*) ok "names the source and line" ;; *) bad "names the source and line" "$out" ;; esac
case "$out" in *"private pattern 1"*) ok "names a private pattern by number only" ;; *) bad "names a private pattern by number only" "$out" ;; esac

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" = 0 ]
