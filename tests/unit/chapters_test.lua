local helpers = require('helpers')
local loader = helpers.loader
local equal, contains, raises = helpers.equal, helpers.contains, helpers.raises

local chapters = loader.common('chapters')

--- Answer the Typst text of blocks, with raw blocks kept as they are.
--- @param blocks pandoc.Blocks
--- @return string
local function typst(blocks)
  return pandoc.write(pandoc.Pandoc(blocks), 'typst')
end

local function doc(markdown)
  return pandoc.read(markdown, 'markdown').blocks
end

local cases = {}

cases['chapters-mark-nested-in-div'] = function()
  local blocks = chapters.mark_nested(doc('# Top\n\n::: {#box}\n# Inside\n:::\n'))
  local text = typst(blocks)
  contains(text, '#[#set heading(bookmarked: true, numbering: none, outlined: false)\n= Inside', 'nested heading marked')
  equal(select(2, text:gsub('bookmarked: true', '')), 1, 'top-level heading not marked')
end

cases['chapters-mark-nested-in-quote'] = function()
  local text = typst(chapters.mark_nested(doc('> # Quoted\n')))
  contains(text, '#[#set heading(bookmarked: true, numbering: none, outlined: false)', 'heading in a quote marked')
end

cases['chapters-mark-nested-class'] = function()
  local text = typst(chapters.mark_nested(doc('# Moved {.kit-nested}\n')))
  contains(text, 'bookmarked: true', 'top-level heading with the class marked')
end

cases['chapters-mark-nested-unlisted'] = function()
  local text = typst(chapters.mark_nested(doc('::: {#box}\n# Hidden {.unlisted}\n:::\n')))
  equal(text:find('bookmarked', 1, true), nil, 'unlisted heading kept')
end

cases['chapters-mark-nested-level-two'] = function()
  local text = typst(chapters.mark_nested(doc('::: {#box}\n## Section\n:::\n')))
  equal(text:find('bookmarked', 1, true), nil, 'level-2 heading kept')
end

cases['chapters-mark-parts-class'] = function()
  local blocks = chapters.mark_parts(doc('# Part one {.part}\n\n# Chapter\n'))
  equal(blocks[1].t, 'RawBlock', 'state update first')
  equal(blocks[1].text, '#kit-part-next.update(true)', 'part state')
  equal(blocks[2].classes:includes('unnumbered'), true, 'part unnumbered')
  equal(blocks[3].classes:includes('unnumbered'), false, 'chapter numbered')
end

cases['chapters-mark-parts-book-block'] = function()
  local blocks = chapters.mark_parts(doc('::: {.quarto-book-part}\n# Appendices\n:::\n\n# A\n'))
  equal(#blocks, 3, 'part block lifted')
  equal(blocks[1].text, '#kit-part-next.update(true)', 'part state')
  equal(blocks[2].classes:includes('part'), true, 'part class added')
end

cases['chapters-mark-chapters-end-call'] = function()
  local blocks = chapters.mark_chapters(doc('# One\n\nText.\n\n## Sub\n\n# Two\n'), { intro = false })
  local text = typst(blocks)
  local _, count = text:gsub('#kit%-chapter%-end%(%)', '')
  equal(count, 2, 'one call per chapter')
  equal(text:find('kit-chapter-intro', 1, true), nil, 'no intro when off')
end

cases['chapters-mark-chapters-skips-nested'] = function()
  local blocks = chapters.mark_chapters(chapters.mark_nested(doc('# Moved {.kit-nested}\n')))
  equal(typst(blocks):find('kit-chapter-end', 1, true), nil, 'nested heading has no call')
end

cases['chapters-mark-chapters-intro'] = function()
  local text = typst(chapters.mark_chapters(doc('# One\n\nFirst *one*, e.g. this. Second.\n')))
  contains(text, '#kit-chapter-intro.update([First #emph[one], e.g.~this.])', 'first sentence')
end

cases['chapters-mark-chapters-description'] = function()
  local text = typst(chapters.mark_chapters(doc('# One {description="Said."}\n\nBody.\n')))
  contains(text, '#kit-chapter-intro.update([Said.])', 'description wins')
end

cases['chapters-mark-chapters-part-no-intro'] = function()
  local blocks = chapters.mark_chapters(chapters.mark_parts(doc('# Part {.part}\n\nText.\n')))
  equal(typst(blocks):find('kit-chapter-intro', 1, true), nil, 'part has no intro')
end

cases['chapters-mark-chapters-needs-no-typst-writer'] = function()
  local blocks = doc('# One\n\n*A* `b#c` "d" $e.\n')
  local write = pandoc.write
  pandoc.write = function(document, format, ...)
    assert(format ~= 'typst', 'Quarto 2 has no Typst writer while filters run')
    return write(document, format, ...)
  end
  local ok, marked = pcall(chapters.mark_chapters, blocks)
  pandoc.write = write
  assert(ok, marked)
  contains(typst(marked), '#kit-chapter-intro.update([#emph[A] `b#c` "d" \\$e.])', 'intro as written')
end

cases['chapters-mark-chapters-intro-no-marker'] = function()
  for description, expected in pairs({
    ['= a'] = '\\= a', ['- a'] = '\\- a', ['+5 a'] = '\\+5 a', ['/a'] = '\\/a', ['1990. a'] = '\\1990. a', ['1.5 a'] = '1.5 a',
  }) do
    local blocks = chapters.mark_chapters(pandoc.Blocks({ pandoc.Header(1, 'One', pandoc.Attr('', {}, { description = description })) }))
    contains(typst(blocks), '#kit-chapter-intro.update([' .. expected .. '])', description)
  end
end

cases['chapters-intro-none'] = function()
  equal(chapters.intro(doc('# One\n\n## Two\n\nText.\n'), 1), nil, 'heading before paragraph')
end

cases['chapters-switches-full'] = function()
  local ctx = helpers.ctx()
  local switches = chapters.switches('full', ctx)
  for _, name in ipairs(chapters.SWITCHES) do
    equal(switches[name], true, name)
  end
end

cases['chapters-switches-compact'] = function()
  local switches = chapters.switches('compact', helpers.ctx())
  for _, name in ipairs(chapters.SWITCHES) do
    equal(switches[name], false, name)
  end
end

cases['chapters-switches-table'] = function()
  local ctx, warnings = helpers.ctx()
  local switches = chapters.switches({ cover = true, ['chapter-contents'] = true, closing = 'yes', extra = true }, ctx)
  equal(switches.cover, true, 'cover')
  equal(switches.chapter_contents, true, 'hyphenated key')
  equal(switches.contents, false, 'missing is off')
  equal(switches.closing, false, 'not a boolean is off')
  equal(#warnings, 2, 'two warnings')
  contains(warnings[1] .. warnings[2], 'closing must be true or false', 'warns on a bad value')
  contains(warnings[1] .. warnings[2], 'unknown layout switch "extra"', 'warns on an unknown key')
end

cases['chapters-switches-nil'] = function()
  local switches = chapters.switches(nil, helpers.ctx())
  equal(switches.cover, false, 'all off')
end

cases['chapters-switches-unknown'] = function()
  raises(function() chapters.switches('wide', helpers.ctx()) end, 'unknown layout "wide"', 'unknown layout')
end

cases['chapters-toc-depth'] = function()
  local ctx = helpers.ctx()
  equal(chapters.toc_depth(nil, ctx), 2, 'default')
  equal(chapters.toc_depth({ ['chapter-toc-depth'] = '3' }, ctx), 3, 'string')
  equal(chapters.toc_depth({ ['chapter-toc-depth'] = 1 }, ctx), 1, 'number')
  raises(function() chapters.toc_depth({ ['chapter-toc-depth'] = 0 }, ctx) end, 'whole number of 1 or more', 'zero')
  raises(function() chapters.toc_depth({ ['chapter-toc-depth'] = '1.5' }, ctx) end, 'not valid', 'fraction')
end

cases['chapters-intro-drops-notes'] = function()
  local blocks = doc('# One\n\nFirst^[A note.] [span]{#mark} *deep^[Again.]*. Second.\n')
  local text = typst(chapters.mark_chapters(blocks))
  local intro = text:match('#kit%-chapter%-intro%.update%(%[(.-)%]%)\n')
  equal(intro:find('footnote', 1, true), nil, 'no note in the introduction')
  equal(intro:find('<mark>', 1, true), nil, 'no identifier in the introduction')
  equal(select(2, text:gsub('#footnote', '')), 2, 'the paragraph keeps its notes')
  equal(select(2, text:gsub('<mark>', '')), 1, 'the paragraph keeps its identifier')
end

cases['chapters-intro-sentence-end'] = function()
  local function intro(text)
    return pandoc.utils.stringify(chapters.intro(doc('# One\n\n' .. text .. '\n'), 1))
  end
  equal(intro('Made in the U.S. today. Next.'), 'Made in the U.S. today.', 'initials end no sentence')
  equal(intro('*It works. It is fast.* Next.'), 'It works.', 'a sentence that ends inside emphasis')
  equal(intro('A **[bold *link*.](https://example.com)** Next.'), 'A bold link.', 'a sentence that ends inside nested marks')
end

--- Install a `quarto` stub that reads the markers of `book_item`.
local function stub_book()
  quarto = quarto or {}
  quarto.base64 = { decode = function(encoded) return (encoded:gsub('_', '"')) end }
  quarto.json = { decode = pandoc.json.decode }
end

--- Answer the marker that Quarto writes before a book item.
local function book_item(kind)
  return pandoc.RawBlock('html', '<!-- quarto-file-metadata: {_bookItemType_:_' .. kind .. '_} -->')
end

cases['chapters-number-appendices'] = function()
  stub_book()
  local blocks = pandoc.Blocks({
    book_item('chapter'), pandoc.Header(1, 'One'),
    pandoc.Div({ book_item('appendix'), pandoc.Header(1, 'Appendices') }, { class = 'quarto-book-part' }),
    book_item('appendix'), pandoc.Header(1, 'Data'),
  })
  local result = chapters.number_appendices(blocks)
  local text = typst(result)
  equal(select(2, text:gsub('#kit%-part%.update%("appendix"%)', '')), 1, 'the appendices start once')
  contains(text, '#set heading(numbering: "A.1")', 'numbering')
  contains(result[3].content[1].text, '#counter(heading).update(0)', 'the start is inside the part divider')
end

cases['chapters-number-appendices-no-divider'] = function()
  stub_book()
  local result = chapters.number_appendices(pandoc.Blocks({ book_item('appendix'), pandoc.Header(1, 'Data') }))
  contains(result[1].text, '#counter(heading).update(0)', 'the start is before the marker')
end

cases['chapters-number-appendices-no-book'] = function()
  equal(chapters.number_appendices(doc('# One\n')), nil, 'a single document')
end

return cases
