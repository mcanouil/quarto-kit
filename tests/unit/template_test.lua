--- Unit tests of `template`: HTML for a template value, on both engines.
---
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil

local helpers = require('helpers')
local equal = helpers.equal

local template = helpers.loader.common('template')
local deck = helpers.loader.common('deck')

local cases = {}

--- Run `fn` as Quarto 2 runs a filter, by the version it reports.
local function on_quarto_2(fn)
  local version = quarto.version
  quarto.version = pandoc.types.Version('2.0.56')
  local ok, err = pcall(fn)
  quarto.version = version
  assert(ok, err)
end

cases['template-block-and-inline-are-raw-html-on-quarto-1'] = function()
  local block = template.block('<b>x</b>')
  equal(pandoc.utils.type(block), 'Blocks', 'a block value')
  equal(block[1].t, 'RawBlock', 'raw block')
  equal(block[1].text, '<b>x</b>', 'markup')
  local inline = template.inline('a&quot;b')
  equal(inline[1].t, 'RawInline', 'raw inline')
  equal(inline[1].format, 'html', 'format')
end

cases['template-block-and-inline-are-strings-on-quarto-2'] = function()
  on_quarto_2(function()
    equal(template.block('<b>x</b>'), '<b>x</b>', 'block')
    equal(template.inline('a&quot;b'), 'a&quot;b', 'inline')
  end)
end

cases['template-text-is-left-to-quarto-1-to-escape'] = function()
  equal(pandoc.utils.stringify(template.text('A & <b>')), 'A & <b>', 'string')
  local inlines = template.text(pandoc.MetaInlines({ pandoc.Emph({ pandoc.Str('e') }) }))
  equal(inlines[1].t, 'Emph', 'inlines keep their formatting')
end

cases['template-text-is-escaped-on-quarto-2'] = function()
  on_quarto_2(function()
    equal(template.text('A & <b> "c"'), 'A &amp; &lt;b&gt; &quot;c&quot;', 'string')
    equal(template.text(pandoc.Inlines({ pandoc.Str('<x>') })), '&lt;x&gt;', 'inlines')
    local name = pandoc.Inlines({ pandoc.Emph({ pandoc.Str('A') }), pandoc.Space(), pandoc.Str('& B <c>') })
    equal(template.text(name), 'A &amp; B &lt;c&gt;', 'emphasis is lost, and the text is escaped')
  end)
end

cases['template-title-slide-text-on-quarto-2'] = function()
  on_quarto_2(function()
    local ctx = helpers.ctx({ ['kit-author-equal'] = 'Equal & <so>' })
    local meta = { title = pandoc.MetaInlines(pandoc.Inlines('Short')) }
    deck.title_slide(meta, {
      kicker = 'K <k>',
      rights = pandoc.Inlines('R & R'),
      duration = { label = 'D <d>', value = '1 & 2' },
      people = { { name = 'A & B <c>', degrees = '<d>', affiliations = { { name = 'X & Y' } }, marks = { equal = true } } },
    }, ctx)
    local data = meta['kit-title-slide']
    local person = data.people[1]
    equal(person.name, 'A &amp; B &lt;c&gt;', 'name')
    equal(person.degrees, '&lt;d&gt;', 'degrees')
    equal(person.affiliations[1].name, 'X &amp; Y', 'affiliation')
    equal(person.marks[1], 'Equal &amp; &lt;so&gt;', 'mark')
    equal(data.kicker, 'K &lt;k&gt;', 'kicker')
    equal(data.rights, 'R &amp; R', 'rights')
    equal(data.duration.label, 'D &lt;d&gt;', 'duration label')
    equal(data.duration.value, '1 &amp; 2', 'duration value')
  end)
end

cases['template-title-slide-on-quarto-2'] = function()
  on_quarto_2(function()
    local ctx = helpers.ctx({ ['kit-author-orcid-profile'] = 'ORCID profile for {name}' })
    local meta = { title = pandoc.MetaInlines(pandoc.Inlines('Short')) }
    deck.title_slide(meta, {
      logo = '<img src="l.svg" alt="">',
      people = { { name = 'Ana', photo = 'a.png', photo_alt = 'x"', orcid = '0000-0002-0000-0000' } },
    }, ctx)
    local data = meta['kit-title-slide']
    equal(data.logo, '<img src="l.svg" alt="">', 'logo markup')
    equal(data.people[1]['photo-alt'], 'x&quot;', 'escaped attribute value')
    equal(data.people[1]['orcid-label'], 'ORCID profile for Ana', 'ORCID label')
  end)
end

return cases
