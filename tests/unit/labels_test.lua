local helpers = require('helpers')
local loader = helpers.loader
local labels = loader.common('labels')
local equal = helpers.equal

--- @type string[] Languages that have a full translation of the labels.
local LANGUAGES = { 'fr', 'de', 'es' }

--- List the placeholder names of a label, sorted.
--- @param text string Label text, for example `Page {n} of {m}`
--- @return string Comma-separated names
local function placeholders(text)
  local found = {}
  for name in text:gmatch('{([%w-]+)}') do found[#found + 1] = name end
  table.sort(found)
  return table.concat(found, ',')
end

local cases = {}

cases['labels-files-same-placeholders'] = function()
  local dir = loader.common_dir()
  local english = assert(labels.read(dir .. '_language.yml'), 'cannot open _language.yml')
  for _, lang in ipairs(LANGUAGES) do
    local name = '_language-' .. lang .. '.yml'
    local other = assert(labels.read(dir .. name), 'cannot open ' .. name)
    for key, value in pairs(english) do
      equal(placeholders(other[key] or ''), placeholders(value), 'placeholders of ' .. key .. ' in ' .. name)
    end
  end
end

cases['labels-region-falls-back-to-language'] = function()
  local fr = labels.load({ loader.common_dir() }, 'fr-CA')
  local base = labels.load({ loader.common_dir() }, 'fr')
  local english = labels.load({ loader.common_dir() }, 'en')
  equal(fr.get('kit-chapter'), base.get('kit-chapter'), 'label of fr-CA')
  equal(fr.get('kit-chapter') == english.get('kit-chapter'), false, 'the label is English')
end

return cases
