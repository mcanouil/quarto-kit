--- Unit tests of `bibliography.lua`.
---
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil

local helpers = require('helpers')
local bibliography = helpers.loader.common('bibliography')
local equal = helpers.equal

local cases = {}

--- Read a document, with raw Typst for each path, as Quarto passes it.
--- @param body string Markdown
--- @param meta table<string, any>|nil Metadata; `refs.bib` is the bibliography
--- @return pandoc.Pandoc
local function document(body, meta)
  local doc = pandoc.read(body, 'markdown')
  doc.meta.bibliography = pandoc.List({ pandoc.Inlines({ pandoc.RawInline('typst', 'my_refs.bib') }) })
  for key, value in pairs(meta or {}) do
    doc.meta[key] = value
  end
  return doc
end

--- Answer the raw Typst blocks of a document, joined.
--- @param doc pandoc.Pandoc
--- @return string
local function raw(doc)
  local texts = {}
  doc:walk({ RawBlock = function(block) texts[#texts + 1] = block.text end })
  return table.concat(texts, '\n')
end

local BODY = 'See @a.\n\n# References\n\n::: {#refs}\n:::\n'

cases['bibliography-fills-refs'] = function()
  local doc = bibliography.place(document(BODY), {})
  equal(raw(doc), '#bibliography(("my_refs.bib",), title: none)', 'call')
  equal(doc.meta['suppress-bibliography'], true, 'the template writes no second one')
  equal(doc.blocks[3].identifier, 'refs', 'the division stays, so a link to it works')
end

cases['bibliography-fills-nested-refs'] = function()
  local doc = bibliography.place(document('See @a.\n\n:::: {.wrapper}\n::: {#refs}\n:::\n::::\n'), {})
  equal(raw(doc), '#bibliography(("my_refs.bib",), title: none)', 'call in a nested division')
end

cases['bibliography-fills-one-refs'] = function()
  local doc = document(BODY)
  doc.blocks:insert(pandoc.Div({}, pandoc.Attr('refs')))
  equal(raw(bibliography.place(doc, {})), '#bibliography(("my_refs.bib",), title: none)', 'one call')
end

cases['bibliography-many-files'] = function()
  local doc = document(BODY, { bibliography = pandoc.List({ 'a.bib', 'b.bib' }) })
  equal(raw(bibliography.place(doc, {})), '#bibliography(("a.bib", "b.bib",), title: none)', 'two files')
end

cases['bibliography-one-file-as-text'] = function()
  local doc = document(BODY, { bibliography = pandoc.Inlines('a.bib') })
  equal(raw(bibliography.place(doc, {})), '#bibliography(("a.bib",), title: none)', 'no list')
end

cases['bibliography-style'] = function()
  local call = '#bibliography(("my_refs.bib",), title: none, style: "%s")'
  local csl = pandoc.Inlines({ pandoc.RawInline('typst', 'my_style.csl') })
  equal(raw(bibliography.place(document(BODY, { csl = csl }), {})), call:format('my_style.csl'), 'csl')
  equal(raw(bibliography.place(document(BODY, { bibliographystyle = 'ieee' }), {})), call:format('ieee'), 'bibliographystyle')
  equal(raw(bibliography.place(document(BODY, { csl = csl, bibliographystyle = 'ieee' }), {})),
    call:format('my_style.csl'), 'csl wins')
end

cases['bibliography-title'] = function()
  equal(raw(bibliography.place(document(BODY), { title = 'Works "cited"' })),
    '#bibliography(("my_refs.bib",), title: "Works \\"cited\\"")', 'title')
end

cases['bibliography-without-refs'] = function()
  local doc = bibliography.place(document('See @a.\n'), {})
  equal(raw(doc), '', 'no call')
  equal(doc.meta['suppress-bibliography'], nil, 'Quarto writes it at its place')
end

cases['bibliography-without-citation'] = function()
  local doc = bibliography.place(document('Text.\n\n::: {#refs}\n:::\n'), {})
  equal(raw(doc), '', 'no call')
  equal(doc.meta['suppress-bibliography'], true, 'no empty bibliography')
end

cases['bibliography-nocite'] = function()
  local nocite = pandoc.read('---\nnocite: "@*"\n---\n', 'markdown').meta.nocite
  local doc = bibliography.place(document('Text.\n\n::: {#refs}\n:::\n', { nocite = nocite }), {})
  equal(raw(doc), '#bibliography(("my_refs.bib",), title: none)', 'nocite cites')
end

cases['bibliography-none'] = function()
  local doc = document(BODY)
  doc.meta.bibliography = nil
  equal(raw(bibliography.place(doc, {})), '', 'no file')
  equal(doc.meta['suppress-bibliography'], nil, 'nothing to hide')
end

cases['bibliography-suppressed-by-the-author'] = function()
  equal(raw(bibliography.place(document(BODY, { ['suppress-bibliography'] = true }), {})), '', 'the author hides it')
end

return cases
