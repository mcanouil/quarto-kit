#!/usr/bin/env bash
#
# run.sh - Test the core in the flat layout that an extension vendors
#
# Builds the core into two staged extensions, `kit` and `other`, each with the
# pinned `quarto-lua-modules` files beside it, then runs the unit tests from
# the stage and compiles the Typst tests. The second copy shows that two extensions do not share modules.
#
# Usage: tests/run.sh
#
# @license MIT
# @copyright 2026 Mickaël Canouil
# @author Mickaël Canouil

set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly here
readonly stage="${here}/_stage"

rm -rf "${stage}"
for name in kit other; do
	vendor="${stage}/_extensions/${name}/_vendor"
	"${here}/../scripts/build.sh" "${vendor}/quarto-kit"
	cp -R "${here}/_extensions/kit/_vendor/quarto-lua-modules" "${vendor}/quarto-lua-modules"
done
mkdir -p "${stage}/tests"
cp -R "${here}/unit" "${stage}/tests/unit"

status=0
"${here}/build.sh" || status=1
"${here}/typst.sh" "${stage}/_extensions/kit/_vendor/quarto-kit" "${stage}/typst" || status=1
"${here}/chapter-contents.sh" "${stage}/_extensions/kit/_vendor/quarto-kit" "${stage}/chapter-contents" || status=1

# One process for each file, at most four at a time. Each writes to its own
# log, so the lines of two files do not mix.
# shellcheck disable=SC2016 # the inner sh expands $0 and $1
find "${stage}/tests/unit" -name '*_test.lua' -print0 |
	xargs -0 -n 1 -P 4 sh -c 'quarto pandoc lua "$0" "$1" >"$1.log" 2>&1' "${here}/run-unit.lua" || status=1

for log in "${stage}"/tests/unit/*.log; do
	printf '# %s\n' "$(basename "${log}" .log)"
	cat "${log}"
done

passed="$(cat "${stage}"/tests/unit/*.log | grep -c '^ok - ' || true)"
printf '\n%s unit cases passed.\n' "${passed}"
if [[ "${status}" -ne 0 ]]; then
	printf 'Some checks failed; see the "not ok" lines and the errors above.\n' >&2
fi
exit "${status}"
