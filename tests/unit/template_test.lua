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
