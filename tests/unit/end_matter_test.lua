local helpers = require('helpers')
local document = require('document_helpers')
local loader = helpers.loader
local equal, contains = helpers.equal, helpers.contains

document.stub()
local end_matter = loader.common('end-matter')

local cases = {}

local META = {
  title = pandoc.Inlines('A page'),
  funding = {
    {
      statement = pandoc.Inlines('Funded.'),
      awards = { { id = 'G-1', source = { { text = 'Agency' } }, recipient = { { name = { literal = 'Ana' } } } } },
    },
  },
  ['by-author'] = { { name = { literal = 'Ana Author' }, roles = { { role = 'software' } } } },
  citation = { type = 'report', issued = '2026-03-04' },
}

cases['end-matter-funding'] = function()
  local ctx = helpers.ctx(document.LABELS)
  local blocks = end_matter.funding(META, ctx)
  equal(pandoc.utils.stringify(blocks[1]), 'Funded.', 'statement')
  equal(pandoc.utils.stringify(blocks[2]), 'Agency (G-1), awarded to Ana', 'award')
  equal(end_matter.funding({}, ctx), nil, 'no funding')
end

--- A CSL style that writes the title alone, between brackets.
local STYLE = [[<?xml version="1.0" encoding="utf-8"?>
<style xmlns="http://purl.org/net/xbiblio/csl" class="in-text" version="1.0">
  <info><title>Title only</title><id>title-only</id></info>
  <citation><layout><text variable="title"/></layout></citation>
  <bibliography><layout prefix="[" suffix="]"><text variable="title"/></layout></bibliography>
</style>
]]

--- Answer the citation text with a `csl` value, in a project directory or in none.
--- @param csl string `csl` of the page
--- @param directory string|nil `quarto.project.directory`
--- @return string
local function cite(csl, directory)
  local saved = quarto
  quarto = directory and { project = { directory = directory } } or nil
  local meta = { title = META.title, citation = META.citation, csl = csl }
  local ok, result = pcall(end_matter.citation, meta, helpers.ctx(document.LABELS))
  quarto = saved
  assert(ok, result)
  return pandoc.utils.stringify(result)
end

--- Call `run` with a temporary project that holds `styles/title.csl`.
--- @param run fun(project: string, style: string)
local function with_style(run)
  pandoc.system.with_temporary_directory('kit-csl', function(project)
    local styles = pandoc.path.join({ project, 'styles' })
    pandoc.system.make_directory(styles)
    local style = pandoc.path.join({ styles, 'title.csl' })
    local handle = assert(io.open(style, 'w'))
    handle:write(STYLE)
    handle:close()
    run(project, style)
  end)
end

cases['end-matter-citation-csl-from-project-root'] = function()
  with_style(function(project)
    equal(cite('/styles/title.csl', project), '[A page]', 'a path from the project root')
  end)
end

cases['end-matter-citation-csl-from-document-root'] = function()
  with_style(function(project)
    pandoc.system.with_working_directory(project, function()
      equal(cite('/styles/title.csl'), '[A page]', 'a path from the root, with no project')
    end)
  end)
end

cases['end-matter-citation-csl-absolute'] = function()
  with_style(function(project, style)
    equal(cite(style, project), '[A page]', 'a path on disk, in a project')
    equal(cite(style, pandoc.path.join({ project, 'elsewhere' })), '[A page]', 'a path on disk, outside the project')
    equal(cite(style), '[A page]', 'a path on disk, with no project')
  end)
end

cases['end-matter-citation-csl-relative'] = function()
  with_style(function(project)
    pandoc.system.with_working_directory(project, function()
      equal(cite('styles/title.csl', project), '[A page]', 'a path from the working directory')
    end)
  end)
end

cases['end-matter-citation-item'] = function()
  local item = end_matter.citation_item(META)
  equal(item.title, 'A page', 'title')
  equal(item.type, 'report', 'type')
  equal(item.issued['date-parts'][1][2], 3, 'date')
  equal(item.author[1].literal, 'Ana Author', 'author')
  equal(end_matter.citation_item({}), nil, 'no citation')
end

cases['end-matter-citation-name-inlines'] = function()
  local item = end_matter.citation_item({ citation = { editor = pandoc.Inlines('Ana Editor') } })
  equal(#item.editor, 1, 'one editor from inlines')
  equal(item.editor[1].family, 'Editor', 'editor family')
end

cases['end-matter-order-by-format'] = function()
  local ctx = helpers.ctx(document.LABELS)
  local html = end_matter.blocks(META, 'html', nil, ctx)
  equal(#html, 2, 'no citation in HTML')
  equal(html[1].classes[2], 'kit-funding', 'funding first')
  equal(html[2].classes[2], 'kit-credit', 'credit second')
  equal(html[1].classes:includes('appendix'), true, 'HTML appendix')
  equal(html[1].content[1].level, 2, 'level 2 in HTML')
  local deck = end_matter.blocks(META, 'revealjs', { funding = false }, ctx)
  equal(deck[1].classes[2], 'kit-credit', 'credit in the deck too')
  equal(deck[2].classes[2], 'kit-citation', 'citation last in the deck')
  contains(pandoc.utils.stringify(deck[2]), 'Ana Author. 2026. A Page.', 'citation entry')
end

cases['end-matter-deck-slides-scroll-unlisted'] = function()
  local ctx = helpers.ctx(document.LABELS)
  local classes = end_matter.blocks(META, 'revealjs', nil, ctx)[1].content[1].classes
  equal(table.concat(classes, ' '), 'unnumbered unlisted scrollable', 'heading classes in a deck')
  classes = end_matter.blocks(META, 'html', nil, ctx)[1].content[1].classes
  equal(table.concat(classes, ' '), 'unnumbered', 'heading classes in HTML')
end

cases['end-matter-typst-calls'] = function()
  local ctx = helpers.ctx(document.LABELS)
  local typst = end_matter.blocks(META, 'typst', nil, ctx)
  equal(#typst, 4, 'funding, credit, citation state and section')
  equal(typst[1].content[1].level, 1, 'level 1 in Typst')
  contains(typst[2].text, '#kit-credit-table("Author contributions (CRediT)", ("Role", "Ana Author"), (("Software", "Contributed"),), legend: none, framed: false)', 'credit call')
  equal(typst[3].content[1].text, '#kit-citation-data.update((title: "Citation", label: "Cite as:", body: [', 'citation state')
  contains(pandoc.utils.stringify(typst[3]), 'Ana Author. 2026. A Page.', 'citation entry')
  equal(typst[4].text, '#kit-citation-section()', 'section call')
  local framed = end_matter.blocks(META, 'typst', { funding = false, citation_in_template = true }, ctx)
  equal(#framed, 2, 'no section call when the template makes it')
  framed = end_matter.blocks(META, 'typst', { funding = false, citation = false, framed = true }, ctx)
  contains(framed[1].text, '("Role", "AA"), (("Software", "\u{2022}"),), legend: "\u{2022} Contributed", framed: true)', 'framed is compact')
end

cases['end-matter-place-after-refs'] = function()
  local blocks = pandoc.Blocks({ pandoc.Para('a'), pandoc.Div({}, pandoc.Attr('refs')), pandoc.Para('b') })
  local placed = end_matter.place(blocks, pandoc.Blocks({ pandoc.Para('m') }))
  equal(pandoc.utils.stringify(placed[3]), 'm', 'after refs')
  placed = end_matter.place(pandoc.Blocks({ pandoc.Para('a') }), pandoc.Blocks({ pandoc.Para('m') }))
  equal(pandoc.utils.stringify(placed[2]), 'm', 'at the end')
end

cases['citation-uses-document-date'] = function()
  local item = end_matter.citation_item({ citation = {}, date = '2026-01-05' }, (helpers.ctx()))
  equal(table.concat(item.issued['date-parts'][1], ', '), '2026, 1, 5', 'date of the document')
  item = end_matter.citation_item({ citation = { issued = '2025' }, date = '2026-01-05' }, (helpers.ctx()))
  equal(item.issued['date-parts'][1][1], 2025, 'the date of the citation wins')
end

cases['citation-date-needs-iso'] = function()
  local ctx, warnings = helpers.ctx()
  local function issued(value)
    local item = end_matter.citation_item({ citation = { issued = value } }, ctx)
    return item.issued and table.concat(item.issued['date-parts'][1], ', ')
  end
  equal(issued('2026'), '2026', 'year')
  equal(issued('2026-01'), '2026, 1', 'year and month')
  equal(issued('2026-01-05T10:00:00Z'), '2026, 1, 5', 'date with a time')
  equal(#warnings, 0, 'no warning for ISO dates')
  equal(issued('5 January 2026'), nil, 'no date')
  equal(#warnings, 1, 'one warning')
  contains(warnings[1], '"5 January 2026"', 'the warning names the value')
  equal(issued('2026-13-05'), nil, 'no month 13')
end

cases['citation-date-unread-by-quarto'] = function()
  local ctx, warnings = helpers.ctx()
  local item = end_matter.citation_item({ citation = { issued = {
    ['date-parts'] = pandoc.List({ pandoc.List({ '', '', '' }) }), raw = '2026-01-01/2026-02-05',
  } } }, ctx)
  equal(item.issued, nil, 'no date')
  contains(warnings[1], '"2026-01-01/2026-02-05"', 'the warning names what the author wrote')
end

cases['citation-follows-lang'] = function()
  local meta = { title = 'Une page', lang = 'fr', citation = { issued = '2026-01-05' } }
  contains(pandoc.utils.stringify(end_matter.citation(meta, (helpers.ctx()))), 'janvier', 'French month')
end

--- Run `fn` as on an engine with no `csljson` reader.
local function without_reader(fn)
  local readers = pandoc.readers
  pandoc.readers = {}
  local ok, result = pcall(fn)
  pandoc.readers = readers
  assert(ok, result)
  return result
end

cases['citation-without-csljson-reader'] = function()
  local meta = { title = 'A page', doi = '10.1/a_b', citation = { issued = '2026-01-05', accessed = '2026-02' } }
  local entry = without_reader(function() return end_matter.citation(meta, (helpers.ctx())) end)
  local text = pandoc.utils.stringify(entry)
  contains(text, '2026', 'year')
  contains(text, 'https://doi.org/10.1/a_b', 'DOI as written')
end

cases['citation-without-citeproc'] = function()
  local ctx, warnings = helpers.ctx(document.LABELS)
  local citeproc = pandoc.utils.citeproc
  pandoc.utils.citeproc = nil
  local ok, blocks = pcall(without_reader, function()
    return end_matter.blocks(META, 'typst', { funding = false, credit = false }, ctx)
  end)
  pandoc.utils.citeproc = citeproc
  assert(ok, blocks)
  equal(#blocks, 0, 'no heading and no entry')
  equal(#warnings, 1, 'one warning')
  contains(warnings[1], 'pandoc.utils.citeproc', 'the warning names the function')
end

return cases
