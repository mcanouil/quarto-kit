--- Shared helpers of the unit tests: loader, a test context, assertions.
---
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil

--- @type string Directory of the staged extensions, which `tests/run.sh` builds.
local EXTENSIONS = (debug.getinfo(1, 'S').source:match('^@(.*[/\\])') or './') .. '../../_extensions/'

local loader = dofile(EXTENSIONS .. 'kit/_vendor/quarto-kit/loader.lua')

local M = { loader = loader }

-- The unit tests run outside a filter, which has no `quarto` global. A module
-- that reads the engine sees Quarto 1.
quarto = quarto or { version = pandoc.types.Version('99.9.9') }

--- Answer the directory of a second copy of the core, vendored by another
--- extension, with a trailing separator.
--- @return string
function M.second_copy()
  return EXTENSIONS .. 'other/_vendor/quarto-kit/'
end

--- Fail with a message that names what was checked.
--- @param actual any
--- @param expected any
--- @param what string
function M.equal(actual, expected, what)
  if actual ~= expected then
    error(string.format('%s: expected %s, got %s', what, tostring(expected), tostring(actual)), 2)
  end
end

--- Fail unless `text` contains `part`, as plain text.
--- @param text string
--- @param part string
--- @param what string
function M.contains(text, part, what)
  if tostring(text):find(part, 1, true) == nil then
    error(string.format('%s: expected "%s" in "%s"', what, part, tostring(text)), 2)
  end
end

--- Fail unless calling `fn` raises an error that contains `part`.
--- @param fn function
--- @param part string
--- @param what string
function M.raises(fn, part, what)
  local ok, err = pcall(fn)
  if ok then
    error(what .. ': expected an error, got none', 2)
  end
  if tostring(err):find(part, 1, true) == nil then
    error(string.format('%s: expected "%s" in the error "%s"', what, part, tostring(err)), 2)
  end
end

--- Answer a context that records warnings instead of logging them.
--- @param labels table<string, string>|nil Labels by key
--- @return KitContext ctx
--- @return string[] warnings Each warning, in order
function M.ctx(labels)
  local warnings = {}
  local ctx = loader.common('context').new({
    name = 'test',
    labels = {
      get = function(key)
        local value = (labels or {})[key]
        assert(value ~= nil, 'unknown label "' .. key .. '"')
        return value
      end,
      all = function() return labels or {} end,
    },
  })
  ctx.warn = function(message)
    warnings[#warnings + 1] = message
  end
  return ctx, warnings
end

return M
