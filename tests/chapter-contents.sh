#!/usr/bin/env bash
#
# chapter-contents.sh - Test the chapter contents in real renders
#
# Renders a small book and a single document with Quarto, and with q2 when it
# is on the PATH, and reads the lists that `chapter-header` gives.
#
# Usage: tests/chapter-contents.sh <kit folder> <work folder>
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

# Empty a folder and write the probe filter there, with the body of its
# `Pandoc` function.
probe() {
	local dir="$1" body="$2"
	rm -rf "${dir:?}"
	mkdir -p "${dir}"
	cat >"${dir}/probe.lua" <<LUA
local loader = dofile('${kit}/loader.lua')
local chapter_header = loader.common('chapter-header')
local ctx = { label = function() return 'In this chapter' end, stop = error }
return { { Pandoc = function(doc)
${body}
  return doc
end } }
LUA
}

# Render in a folder, and show the log when it fails.
render() {
	local label="$1" engine="$2" dir="$3"
	shift 3
	if ! (cd "${dir}" && "${engine}" render "$@" >render.log 2>&1); then
		cat "${dir}/render.log"
		check "${label}: ${engine} renders" false
		return 1
	fi
}

single() {
	local engine="$1" dir="$2"
	probe "${dir}" '  doc.blocks = chapter_header.insert(doc.blocks, 2, ctx)'
	cat >"${dir}/report.qmd" <<'QMD'
---
title: Report
number-sections: true
format: html
filters:
  - path: probe.lua
    at: post-quarto
---

# One

## First

### Deep

# Two

## Second
QMD
	render report "${engine}" "${dir}" report.qmd || return 0
	local page="${dir}/report.html"
	check "report: ${engine} one list for each chapter" \
		test "$(grep -o '<nav class="kit-chapter-contents"' "${page}" | wc -l | tr -d ' ')" = 2
	check "report: ${engine} list of the first chapter" grep -qF 'aria-label="In this chapter, 1 One"' "${page}"
	check "report: ${engine} nested section" \
		grep -qF '<li class="kit-chapter-contents-level-2"><a href="#deep">' "${page}"
}

# Run the checks of one engine, and answer whether all of them passed.
checks() {
	local engine="$1" book page
	if ! command -v "${engine}" >/dev/null 2>&1; then
		printf 'skip - chapter contents: %s is not on the PATH\n' "${engine}"
		return 0
	fi
	single "${engine}" "${work}/${engine}-report"
	book="${work}/${engine}-book"
	probe "${book}" "$(
		cat <<'LUA'
  local page = chapter_header.book(doc.blocks, 2, ctx)
  if page ~= nil and page.html ~= nil then
    doc.blocks:insert(pandoc.RawBlock('html', '<div id="probe">' .. page.kind .. ' ' .. page.html .. '</div>'))
  end
LUA
	)"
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
	render book "${engine}" "${book}" || return 1
	page="${book}/_book/chapter.html"
	check "book: ${engine} chapter kind" has "${page}" '<div id="probe">chapter '
	check "book: ${engine} first section" has "${page}" '<li class="kit-chapter-contents-level-1"><a href="#first">'
	check "book: ${engine} nested section" has "${page}" '<li class="kit-chapter-contents-level-2"><a href="#deep">'
	check "book: ${engine} second section" has "${page}" 'href="#second"'
	check "book: ${engine} appendix kind" has "${book}/_book/appendix.html" '<div id="probe">appendix '
	check "book: ${engine} no list for an unnumbered page" test -z "$(list "${book}/_book/index.html")"
	return "${failed}"
}

# The engines run at the same time, each with its own log, printed in order.
mkdir -p "${work}"
checks quarto >"${work}/quarto.log" 2>&1 &
quarto_job=$!
checks q2 >"${work}/q2.log" 2>&1 &
q2_job=$!
status=0
wait "${quarto_job}" || status=1
wait "${q2_job}" || status=1
cat "${work}/quarto.log" "${work}/q2.log"
exit "${status}"
