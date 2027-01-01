#!/usr/bin/env bash
#
# book.sh - Test the chapter contents of a book page in a real render
#
# Renders a small book with Quarto, and with q2 when it is on the PATH, and
# reads the list that `chapter-header` gives for each page.
#
# Usage: tests/book.sh <kit folder> <work folder>
#
# @license MIT
# @copyright 2026 Mickaël Canouil
# @author Mickaël Canouil

set -euo pipefail

kit="$(cd "$1" && pwd)"
readonly kit
readonly work="$2"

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

# Answer the list of a page, and its kind.
list() { grep -o '<div id="probe">.*' "$1" || true; }

# shellcheck disable=SC2329 # `check` runs it by name.
has() { grep -qF -- "$2" <<<"$(list "$1")"; }

for engine in quarto q2; do
	if ! command -v "${engine}" >/dev/null 2>&1; then
		printf 'skip - book: %s is not on the PATH\n' "${engine}"
		continue
	fi
	book="${work}/${engine}"
	rm -rf "${book:?}"
	mkdir -p "${book}"
	cat >"${book}/probe.lua" <<LUA
local loader = dofile('${kit}/loader.lua')
local chapter_header = loader.common('chapter-header')
local ctx = { label = function() return 'In this chapter' end, stop = error }
return { { Pandoc = function(doc)
  local page = chapter_header.book(doc.blocks, 2, ctx)
  if page ~= nil and page.html ~= nil then
    doc.blocks:insert(pandoc.RawBlock('html', '<div id="probe">' .. page.kind .. ' ' .. page.html .. '</div>'))
  end
  return doc
end } }
LUA
	cat >"${book}/_quarto.yml" <<'YAML'
project:
  type: book
book:
  title: Book
  chapters:
    - index.qmd
    - chapter.qmd
  appendices:
    - appendix.qmd
format: html
filters:
  - path: probe.lua
    at: post-quarto
YAML
	printf '# Preface {.unnumbered}\n\n## Unnumbered section\n' >"${book}/index.qmd"
	printf '# Chapter\n\n## First\n\n### Deep\n\n## Second\n' >"${book}/chapter.qmd"
	printf '# Appendix\n\n## Extra\n' >"${book}/appendix.qmd"
	if ! (cd "${book}" && "${engine}" render >render.log 2>&1); then
		cat "${book}/render.log"
		check "book: ${engine} renders" false
		continue
	fi
	page="${book}/_book/chapter.html"
	check "book: ${engine} chapter kind" has "${page}" '<div id="probe">chapter '
	check "book: ${engine} first section" has "${page}" '<li class="kit-chapter-contents-level-1"><a href="#first">'
	check "book: ${engine} nested section" has "${page}" '<li class="kit-chapter-contents-level-2"><a href="#deep">'
	check "book: ${engine} second section" has "${page}" 'href="#second"'
	check "book: ${engine} appendix kind" has "${book}/_book/appendix.html" '<div id="probe">appendix '
	check "book: ${engine} no list for an unnumbered page" test -z "$(list "${book}/_book/index.html")"
done

exit "${failed}"
