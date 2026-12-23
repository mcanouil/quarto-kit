#!/usr/bin/env bash
#
# build.sh - Flatten the core into the files of a release
#
# Usage:
#   build.sh <dest>                       Copy each file of `kit/*/` and `LICENSE` into <dest>.
#   build.sh --manifest <version> <dest>  Print the `quarto-kit` source of `_dependencies.yml`
#                                         for the files that a build wrote in <dest>.
#
# A release has no folders, so two files with the same name stop the build.
#
# @license MIT
# @copyright 2026 Mickaël Canouil
# @author Mickaël Canouil

set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly root
# The tests build another folder.
readonly source_dir="${KIT_SOURCE:-${root}/kit}"

usage() {
	printf 'Usage: build.sh <dest>\n       build.sh --manifest <version> <dest>\n' >&2
	exit 2
}

fail() {
	printf 'Error: %s\n' "$1" >&2
	exit 1
}

sha256() {
	if command -v sha256sum >/dev/null 2>&1; then
		sha256sum "$1" | cut -d ' ' -f 1
	else
		shasum -a 256 "$1" | cut -d ' ' -f 1
	fi
}

build() {
	local dest="$1" file name other
	if [[ -d "${dest}" && -n "$(ls -A "${dest}")" ]]; then
		fail "${dest} is not empty; give a new folder, so that no old file enters the release."
	fi
	mkdir -p "${dest}"
	for file in "${source_dir}"/*/*; do
		[[ -f "${file}" ]] || fail "${file} is not a file; kit/ holds one level of folders."
		name="$(basename "${file}")"
		if [[ -e "${dest}/${name}" ]]; then
			for other in "${source_dir}"/*/"${name}"; do break; done
			fail "two files are named ${name}: ${other} and ${file}. Rename one."
		fi
		cp "${file}" "${dest}/${name}"
	done
	cp "${root}/LICENSE" "${dest}/LICENSE"
}

# The licence is not in the list: `vendor.sh` fetches it from the tag.
manifest() {
	local version="$1" dest="$2" file sum
	[[ -f "${dest}/loader.lua" ]] || fail "${dest} holds no build; run build.sh ${dest} first."
	cat <<YAML
  quarto-kit:
    origin: "https://github.com/mcanouil/quarto-kit"
    fetch: "{origin}/releases/download/{version}/{file}"
    version: "${version}"
    licence: MIT
    files:
YAML
	for file in "${dest}"/*; do
		[[ "$(basename "${file}")" != LICENSE ]] || continue
		sum="$(sha256 "${file}")"
		printf '      %s:\n        sha256: "%s"\n        runtime: any\n' "$(basename "${file}")" "${sum}"
	done
}

case "${1:-}" in
"" | -h | --help) usage ;;
--manifest)
	[[ $# -eq 3 ]] || usage
	manifest "$2" "$3"
	;;
-*) usage ;;
*)
	[[ $# -eq 1 ]] || usage
	build "$1"
	;;
esac
