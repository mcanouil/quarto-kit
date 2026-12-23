--- Unit tests of `quote.lua`.
---
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil

local helpers = require('helpers')
local quote = helpers.loader.common('quote')
local equal, raises = helpers.equal, helpers.raises

local EM, EN = '\u{2014}', '\u{2013}'

local cases = {}

--- Read a block quote from Markdown.
--- @param markdown string
--- @return pandoc.BlockQuote
local function read(markdown)
  return pandoc.read(markdown, 'markdown').blocks[1]
end

--- @param markdown string
--- @return string|nil attribution
--- @return integer|nil count Number of blocks of the body
local function parts(markdown)
  local attribution, body = quote.attribution(read(markdown), (helpers.ctx()))
  return attribution and pandoc.utils.stringify(attribution), body and #body
end

cases['quote-dash-attribution'] = function()
  for _, dash in ipairs({ EM, EN, '--', '---' }) do
    for _, gap in ipairs({ ' ', '' }) do
      local attribution, count = parts('> Text.\n>\n> ' .. dash .. gap .. 'Ada Lovelace')
      equal(attribution, 'Ada Lovelace', 'attribution after "' .. dash .. gap .. '"')
      equal(count, 1, 'body without the attribution')
    end
  end
end

cases['quote-dash-as-text'] = function()
  local source = pandoc.BlockQuote({ pandoc.Para('Text.'), pandoc.Para({ pandoc.Str('--'), pandoc.Space(), pandoc.Str('Ada') }) })
  equal(pandoc.utils.stringify(quote.attribution(source, (helpers.ctx()))), 'Ada', 'two hyphens with smart off')
end

cases['quote-keeps-formatting'] = function()
  local attribution = quote.attribution(read('> Text.\n>\n> ' .. EM .. ' Ada, *Notes*'), (helpers.ctx()))
  equal(attribution[#attribution].t, 'Emph', 'emphasis of the source')
end

cases['quote-footer-attribution'] = function()
  local attribution, count = parts('> One.\n>\n> Two.\n>\n> <footer>Ada Lovelace</footer>')
  equal(attribution, 'Ada Lovelace', 'footer content')
  equal(count, 2, 'body without the footer')
end

cases['quote-footer-after-a-dash'] = function()
  local attribution, count = parts('> ' .. EM .. ' Hello.\n>\n> <footer>Ada</footer>')
  equal(attribution, 'Ada', 'the footer names the source')
  equal(count, 1, 'the dialogue line stays')
end

cases['quote-footer-alone'] = function()
  equal(parts('> <footer>Ada</footer>'), nil, 'no quoted text')
end

cases['quote-dialogue-has-no-attribution'] = function()
  equal(parts('> ' .. EM .. ' Hello.\n>\n> ' .. EM .. ' Good morning.'), nil, 'two lines of dialogue')
  equal(parts('> ' .. EM .. ' Hello.\n>\n> Text.\n>\n> ' .. EN .. ' Good morning.'), nil, 'dialogue around a text')
end

cases['quote-negative-number-has-no-attribution'] = function()
  equal(parts('> It was cold.\n>\n> ' .. EN .. '5 degrees at noon.'), nil, 'a dash and a digit')
end

cases['quote-year-after-a-space'] = function()
  equal(parts('> Text.\n>\n> ' .. EM .. ' 1984, George Orwell'), '1984, George Orwell', 'a source that starts with a digit')
end

cases['quote-without-attribution'] = function()
  equal(parts('> Text.\n>\n> More text.'), nil, 'no dash')
  equal(parts('> ' .. EM .. ' Ada'), nil, 'one paragraph')
end

cases['quote-only-a-dash-stops'] = function()
  raises(function() parts('> Text.\n>\n> ' .. EM) end, 'holds only a dash', 'a dash with no source')
end

cases['quote-leaves-the-block'] = function()
  local source = read('> Text.\n>\n> ' .. EM .. ' Ada')
  quote.attribution(source, (helpers.ctx()))
  equal(#source.content, 2, 'content of the quote')
  equal(pandoc.utils.stringify(source.content[2]), EM .. ' Ada', 'text of the last paragraph')
end

return cases
