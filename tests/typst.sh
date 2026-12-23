#!/usr/bin/env bash
#
# typst.sh - Compile each test document of tests/typst/ with the Typst parts of a build
#
# The parts are Pandoc template partials, so each document is the parts and
# the test body, written through Pandoc, then compiled as PDF/UA-1. A test
# passes when it compiles: its own `assert` calls stop the compilation.
#
# Usage: tests/typst.sh <build> <work>
#
# @license MIT
# @copyright 2026 Mickaël Canouil
# @author Mickaël Canouil

set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly here
readonly build="$1" work="$2"
# The order in which an extension lists the partials.
readonly parts=(tokens elements motifs chrome authors title toc closing workshop)

mkdir -p "${work}"
quarto pandoc lua - "${build}" "${work}/meta.json" <<'LUA'
local loader = dofile(arg[1] .. '/loader.lua')
local ctx = loader.common('context').new({ name = 'test', labels = { get = tostring, all = function() return {} end } })
local tokens = loader.common('palette').resolve({ preset = 'gold' }, 'light', nil, nil, ctx)
local plain = {}
for name, value in pairs(tokens) do plain[name] = value:gsub('#', '') end
local file = assert(io.open(arg[2], 'w'))
file:write(pandoc.json.encode({ ['kit-tokens'] = plain, ['kit-preset'] = 'gold', lang = 'en' }))
file:close()
LUA

status=0
for test in "${here}"/typst/*.typ; do
	name="$(basename "${test}" .typ)"
	{
		printf '#set document(title: "Test")\n#set text(lang: "en")\n'
		# The extension defines the labels.
		printf '#let kit-label(key) = key\n'
		for part in "${parts[@]}"; do cat "${build}/${part}.typ"; done
		cat "${test}"
	} >"${work}/${name}.template"
	if quarto pandoc --from markdown --to typst --template "${work}/${name}.template" \
		--metadata-file "${work}/meta.json" --output "${work}/${name}.typ" </dev/null &&
		quarto typst compile --pdf-standard ua-1 "${work}/${name}.typ" "${work}/${name}.pdf"; then
		printf 'ok - typst-%s\n' "${name}"
	else
		printf 'not ok - typst-%s\n' "${name}"
		status=1
	fi
done
exit "${status}"
