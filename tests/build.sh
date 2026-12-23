#!/usr/bin/env bash
#
# build.sh - Tests of scripts/build.sh
#
# @license MIT
# @copyright 2026 Mickaël Canouil
# @author Mickaël Canouil

set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly root
readonly script="${root}/scripts/build.sh"
work="$(mktemp -d)"
readonly work
trap 'rm -rf "${work}"' EXIT

failed=0
check() {
	local what="$1"
	shift
	if "$@"; then
		printf 'ok - %s\n' "${what}"
	else
		printf 'not ok - %s\n' "${what}"
		failed=1
	fi
}

# shellcheck disable=SC2329 # `check` runs it by name.
# stops_with <text> <command...>: the command fails and its message has the text.
stops_with() {
	local text="$1" output
	shift
	if output="$("$@" 2>&1)"; then return 1; fi
	[[ "${output}" == *"${text}"* ]]
}

names() { find "$1" -type f -exec basename {} \; | sort; }

"${script}" "${work}/out"
check "every core file and the licence are in the output" \
	test "$(names "${work}/out")" = "$({
		names "${root}/kit"
		echo LICENSE
	} | sort)"
check "the output has no folder" test -z "$(find "${work}/out" -mindepth 1 -type d)"
check "a folder with files is refused" stops_with "is not empty" "${script}" "${work}/out"

mkdir -p "${work}/kit/a" "${work}/kit/b"
touch "${work}/kit/a/x.lua" "${work}/kit/b/x.lua"
check "two files with one name stop the build, with both paths" \
	stops_with "${work}/kit/a/x.lua and ${work}/kit/b/x.lua" env KIT_SOURCE="${work}/kit" "${script}" "${work}/clash"

"${script}" --manifest 1.2.3 "${work}/out" >"${work}/manifest.yml"
check "the manifest gives the version" grep -qx '    version: "1.2.3"' "${work}/manifest.yml"
check "the manifest gives each file but the licence" \
	test "$(sed -n 's/^      \([^ ]*\):$/\1/p' "${work}/manifest.yml" | sort)" = "$(names "${root}/kit")"
sum="$(openssl dgst -sha256 -r "${work}/out/loader.lua" | cut -d ' ' -f 1)"
check "the manifest gives the checksum of a file" grep -qF "        sha256: \"${sum}\"" "${work}/manifest.yml"
check "a manifest needs a build" stops_with "holds no build" "${script}" --manifest 1.2.3 "${work}/none"

exit "${failed}"
