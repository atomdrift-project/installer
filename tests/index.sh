#!/bin/sh
# Keep the human-facing installer page aligned with the actual entry points,
# supported operating systems, and security-relevant installer behavior.

set -eu

TEST_ROOT=$(CDPATH='' cd "$(dirname "$0")/.." && pwd)
PAGE="$TEST_ROOT/index.html"

fail() {
	printf 'not ok - %s\n' "$1" >&2
	exit 1
}

assert_page_contains() {
	grep -F "$1" "$PAGE" >/dev/null || fail "installer page is missing: $1"
}

[ -s "$PAGE" ] || fail 'index.html is missing or empty'

# Every generated installer needs a card, and every card needs a real installer
# behind it. A tool added to products/ but not to the page is unreachable; a
# command on the page with no installer behind it is a 404 in someone's shell.
for conf in "$TEST_ROOT"/products/*.conf; do
	product=$(basename "$conf" .conf)
	assert_page_contains "curl -fsSL https://install.atomdrift.org/$product.sh | sh"
	assert_page_contains "data-installer=\"$product\""
	[ -f "$TEST_ROOT/$product.sh" ] || fail "page offers $product.sh, which is not checked in"
done

# Collected rather than failed on inside the loop: the loop is the far side of a
# pipe, so an exit there would end a subshell and leave the test passing.
missing=$(grep -oE 'install\.atomdrift\.org/[a-z-]+\.(sh|ps1)' "$PAGE" | cut -d/ -f2 | sort -u |
	while IFS= read -r offered; do
		[ -f "$TEST_ROOT/$offered" ] || printf ' %s' "$offered"
	done)
[ -z "$missing" ] || fail "page offers installers this repository does not have:$missing"

# Every PowerShell installer needs its command on the page: PowerShell is how
# Windows users reach one, since the shell installer refuses to run there.
for ps1 in "$TEST_ROOT"/*.ps1; do
	assert_page_contains "irm https://install.atomdrift.org/$(basename "$ps1") | iex"
done
assert_page_contains 'class="terminal terminal-windows"'
assert_page_contains 'class="command-target"'

assert_page_contains "The open-source malware scanner that doesn’t suck."
assert_page_contains 'files, directories, archives, packages, URLs, and running processes'
assert_page_contains 'no cloud scanner, API key, GPU, or sample upload required'
assert_page_contains 'Uses Homebrew when available'
assert_page_contains 'https://github.com/atomdrift-project/scan/releases/latest'
assert_page_contains 'SHA256SUMS'
assert_page_contains 'before replacing anything'
assert_page_contains 'x86-64 · ARM64 · ARMv6/ARMv7 hard-float · LoongArch64 · s390x · RISC-V 64 · POWER64LE'

# isomer is an early build, and hood is in beta. The page has to say so beside
# the command, not leave a reader to find out from a README.
awk '
	index($0, "data-installer=\"isomer\"") { found = 1 }
	found && /class="badge">experimental</ { ok = 1; exit }
	found && /<\/article>/ { exit }
	END { exit(ok ? 0 : 1) }
' "$PAGE" || fail "installer page no longer labels isomer as experimental"

awk '
	index($0, "data-installer=\"hood\"") { found = 1 }
	found && /class="badge">beta</ { ok = 1; exit }
	found && /<\/article>/ { exit }
	END { exit(ok ? 0 : 1) }
' "$PAGE" || fail "installer page no longer labels hood as beta"

for hidden in isomer-action action.sh; do
	if grep -F "$hidden" "$PAGE" >/dev/null; then
		fail "installer page still exposes $hidden"
	fi
done

if grep -F 'Linux binaries:' "$PAGE" >/dev/null; then
	fail 'installer page still labels the shared architecture list as Linux-only'
fi

if grep -F 'atomdrift/tap' "$PAGE" >/dev/null; then
	fail 'installer page still uses the legacy tap namespace'
fi

for platform in macOS Linux BSD Solaris illumos Android Windows; do
	assert_page_contains "$platform"
done

for unsupported in DragonFly Haiku GhostBSD BlissOS GNU/Hurd; do
	if grep -F "$unsupported" "$PAGE" >/dev/null; then
		fail "installer page presents an experimental compatibility target: $unsupported"
	fi
done

printf 'ok - concise installer page, supported platforms, and security behavior\n'
