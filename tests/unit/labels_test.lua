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

--- Run a function with the document that Quarto gives a filter.
--- @param lang string|nil Document language
--- @param language table<string, any> Language table of Quarto
--- @param run fun(reads: { count: integer })
local function with_document(lang, language, run)
  local before = quarto
  local reads = { count = 0 }
  quarto = {
    metadata = {
      get = function(key)
        equal(key, 'lang', 'metadata key')
        reads.count = reads.count + 1
        return lang and pandoc.Inlines(lang) or nil
      end,
    },
    doc = { language = language },
  }
  local ok, err = pcall(run, reads)
  quarto = before
  assert(ok, err)
end

cases['labels-lazy-reads-language-once'] = function()
  local french = labels.load({ loader.common_dir() }, 'fr')
  with_document('fr', {}, function(reads)
    local lazy = labels.lazy({ loader.common_dir() })
    equal(reads.count, 0, 'nothing read before the first use')
    equal(lazy.get('kit-chapter'), french.get('kit-chapter'), 'label of the document language')
    lazy.get('kit-part')
    lazy.all()
    equal(reads.count, 1, 'language read once')
  end)
end

cases['labels-lazy-document-language-wins'] = function()
  with_document(nil, { ['kit-chapter'] = 'Module', ['kit-part'] = { nested = 'x' } }, function()
    local lazy = labels.lazy({ loader.common_dir() })
    local english = labels.load({ loader.common_dir() }, nil)
    equal(lazy.get('kit-chapter'), 'Module', 'replaced label')
    equal(lazy.all()['kit-chapter'], 'Module', 'replaced label in the list')
    equal(lazy.get('kit-part'), english.get('kit-part'), 'a map is no label')
  end)
end

cases['labels-typst-takes-quarto-labels'] = function()
  local language = { ['section-title-abstract'] = 'Samenvatting', ['title-block-keywords'] = 'Trefwoorden' }
  with_document('nl', language, function()
    local lazy = labels.lazy({ loader.common_dir() })
    local typst = labels.typst(lazy, { labels = { abstract = pandoc.Inlines('In short') } })
    equal(typst['kit-abstract'], 'In short', 'abstract-title of the document')
    equal(typst['kit-keywords'], 'Trefwoorden', 'label of Quarto')
    equal(typst['kit-chapter'], lazy.get('kit-chapter'), 'other label')
  end)
end

cases['labels-typst-document-label-wins'] = function()
  with_document('en', { ['kit-abstract'] = 'Own' }, function()
    local lazy = labels.lazy({ loader.common_dir() })
    equal(labels.typst(lazy, { labels = { abstract = 'In short' } })['kit-abstract'], 'Own', 'kit label of the document')
    equal(labels.typst(lazy, {})['kit-keywords'], lazy.get('kit-keywords'), 'no Quarto label')
  end)
end

return cases
