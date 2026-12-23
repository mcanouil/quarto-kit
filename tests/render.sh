#!/usr/bin/env bash
#
# render.sh - Check the look and the accessibility of the core in an extension
#
# Renders the documents of tests/render/ with a copy of an extension that
# vendors a build of the core, then checks them in a browser and in the PDF.
#
# Usage: tests/render.sh <repository>/_extensions/<name> [work folder]
#
# Requires, beside Quarto: node, pdftotext from poppler, veraPDF
# (`quarto install verapdf`), a Chromium-based browser (CHROME_PATH), and the
# shared check functions of quarto-extension-test: EXTENSION_TEST_CHECKS gives
# the path of its `checks` folder.
#
# Run one at a time: `quarto call axe` always uses the port 9222.
#
# @license MIT
# @copyright 2026 Mickaël Canouil
# @author Mickaël Canouil

set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly here
: "${EXTENSION_TEST_CHECKS:?set it to the checks folder of quarto-extension-test}"
extension="$(cd "$1" && pwd)"
readonly extension
name="$(basename "${extension}")"
work="${2:-}"
if [[ -z "${work}" ]]; then
	work="$(mktemp -d)"
	trap 'rm -rf "${work}"' EXIT
fi
readonly work

# shellcheck source=/dev/null
source "${EXTENSION_TEST_CHECKS}/lib.sh"
need node
need pdftotext
find_browser
find_verapdf

mkdir -p "${work}"
rm -rf "${work:?}/render"
cp -R "${here}/render" "${work}/render"
cd "${work}/render"
grep -rl '@format@' . --include='*.qmd' --include='_quarto.yml' | while IFS= read -r file; do
	sed "s/@format@/${name}/g" "${file}" >"${file}.new"
	mv "${file}.new" "${file}"
done

# Render the document of a folder and check it. Each folder has its own copy of
# the extension, because Quarto locks its cache during a render.
check_folder() {
	cd "$1"
	mkdir _extensions
	cp -R "${extension}" "_extensions/${name}"
	local target="$1.qmd"
	if [[ "$1" == site ]]; then target=.; fi
	if ! quarto render "${target}" >render.log 2>&1; then
		cat render.log >&2
		bail "$1 did not render with ${name}"
	fi
	local failed=0
	case "$1" in
	paper)
		pdftotext -bbox paper.pdf words.html
		node check.mjs words.html || failed=1
		expect "paper-pdf-ua-1" "a PDF that veraPDF accepts as PDF/UA-1" verapdf_ua1 paper.pdf
		;;
	*)
		node check.mjs "${browser_bin:?}" || failed=1
		;;
	esac
	if [[ "${tap_n:?}" -gt 0 ]]; then tap_done || failed=1; fi
	[[ "${failed}" -eq 0 ]]
}

folders=(page site deck paper)
pids=()
for folder in "${folders[@]}"; do
	(check_folder "${folder}") >"${folder}.log" 2>&1 &
	pids+=("$!")
done
status=0
for index in "${!folders[@]}"; do
	wait "${pids[index]}" || status=1
	printf '# %s\n' "${folders[index]}"
	cat "${folders[index]}.log"
done
# The scans run alone: `quarto call axe` drops a page when others run beside it.
for page in page deck; do
	# shellcheck disable=SC2034 # axe_clean of lib.sh reads it
	output="${PWD}/${page}/${page}.html"
	[[ -f "${output}" ]] && expect "axe-${page}" "no finding of axe-core" axe_clean
done
tap_done || status=1
exit "${status}"
