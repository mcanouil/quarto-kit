local helpers = require('helpers')
local contains, equal = helpers.contains, helpers.equal

local HERE = pandoc.path.directory(debug.getinfo(1, 'S').source:sub(2))
local KIT = pandoc.path.join({ HERE, '..', '..', '_extensions', 'kit', '_vendor', 'quarto-kit' })

local function title_block(metadata)
  local handle = assert(io.open(pandoc.path.join({ KIT, 'title-block.html' }), 'r'))
  local template = pandoc.template.compile(handle:read('a'))
  handle:close()
  metadata['kit-title-block'] = pandoc.MetaMap({ region = true, kicker = 'Kicker' })
  return pandoc.write(pandoc.Pandoc({}, pandoc.Meta(metadata)), 'html', { template = template })
end

local cases = {}

cases['title-block-region-has-the-name-of-its-title'] = function()
  local html = title_block({ title = pandoc.MetaInlines({ pandoc.Str('Title') }) })
  contains(html, 'role="region" aria-labelledby="kit-title"', 'region')
  contains(html, 'id="kit-title"', 'id of the title')
end

cases['title-block-without-title-has-no-region'] = function()
  equal(title_block({}):find('aria-labelledby="kit-title"', 1, true), nil, 'region')
end

return cases
