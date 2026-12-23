--- Unit tests of the metadata helpers of `context.lua`.
---
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil

local helpers = require('helpers')
local context = helpers.loader.common('context')
local equal = helpers.equal

local cases = {}

--- Answer `context.in_site` for a page of a project, as Quarto 1 shows the
--- project to a filter.
--- @param project string|nil Content of `_quarto.yml`, nil for no project
--- @param info table|nil What `QUARTO_EXECUTE_INFO` names, nil when it is unset
--- @param meta table|nil Document metadata
--- @return boolean
local function in_site(project, info, meta)
  local getenv, before = os.getenv, quarto
  return pandoc.system.with_temporary_directory('kit-site', function(dir)
    if project ~= nil then
      local file = assert(io.open(pandoc.path.join({ dir, '_quarto.yml' }), 'w'))
      file:write(project)
      file:close()
    end
    local info_path = nil
    if info ~= nil then
      info_path = pandoc.path.join({ dir, 'info.json' })
      local file = assert(io.open(info_path, 'w'))
      file:write(pandoc.json.encode(info))
      file:close()
    end
    os.getenv = function(name)
      if name == 'QUARTO_EXECUTE_INFO' then return info_path end
      if name == 'QUARTO_PROFILE' then return nil end
      return getenv(name)
    end
    quarto = {
      version = pandoc.types.Version('1.12.4'),
      project = { directory = dir },
      doc = { input_file = '/site/page.qmd' },
      json = { decode = function(text) return pandoc.json.decode(text, false) end },
    }
    local ok, answer = pcall(context.in_site, meta or {})
    os.getenv, quarto = getenv, before
    assert(ok, answer)
    return answer
  end)
end

local WEBSITE = 'project:\n  type: website\nwebsite:\n  title: Site\n'

--- @param document string Path of the document that the information describes
--- @param metadata table
--- @return table
local function info(document, metadata)
  return { ['document-path'] = document, format = { metadata = metadata } }
end

cases['in-site-website'] = function()
  equal(in_site(WEBSITE, info('/site/page.qmd', { website = { title = 'Site' } })), true, 'page of a website')
end

cases['in-site-frozen-first'] = function()
  equal(in_site(WEBSITE, nil), true, 'frozen page before any page that executes')
end

cases['in-site-frozen-later'] = function()
  equal(in_site(WEBSITE, info('/site/other.qmd', { website = { title = 'Site' } })), true, 'frozen page after another page')
end

cases['in-site-book'] = function()
  equal(in_site('project:\n  type: book\nbook:\n  title: Book\n', nil, { book = {} }), true, 'chapter of a book')
end

cases['in-site-alone'] = function()
  equal(in_site(nil, info('/site/page.qmd', { title = 'Page' })), false, 'page alone')
  equal(in_site(nil, nil), false, 'page alone, no information')
  equal(in_site('project:\n  type: default\n', info('/site/page.qmd', { project = {} })), false, 'default project')
end

cases['text-of-metadata'] = function()
  equal(context.text(nil), nil, 'unset')
  equal(context.text(''), nil, 'empty text')
  equal(context.text(pandoc.Inlines({})), nil, 'empty inlines')
  equal(context.text('a b'), 'a b', 'text')
  equal(context.text(pandoc.Inlines({ pandoc.Emph('a'), pandoc.Space(), pandoc.Str('b') })), 'a b', 'inlines')
  equal(context.text(false), 'false', 'boolean')
end

return cases
