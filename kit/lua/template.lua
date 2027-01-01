--- @module "template"
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief HTML for a value that a template partial writes
--- @description A filter gives HTML to a template partial through the metadata.
--- Quarto 1 writes a raw HTML block or inline as it is, and escapes a string.
--- Quarto 2 writes a string as it is, and writes nothing for a raw HTML element.
--- The value therefore depends on the engine. Raw content of the document body
--- needs none of this.

local M = {}

--- Answer whether Quarto 1 runs the filter. Its development builds report 99.9.9.
--- @return boolean
local function is_quarto_1()
  local version = quarto.version
  return version >= '1' and (version < '2' or version >= '99')
end

--- Answer block HTML as the value of a template variable.
--- @param markup string HTML
--- @return pandoc.MetaBlocks|string
function M.block(markup)
  if is_quarto_1() then
    return pandoc.MetaBlocks({ pandoc.RawBlock('html', markup) })
  end
  return markup
end

--- Answer inline HTML as the value of a template variable.
--- @param markup string HTML, with its text escaped
--- @return pandoc.MetaInlines|string
function M.inline(markup)
  if is_quarto_1() then
    return pandoc.MetaInlines({ pandoc.RawInline('html', markup) })
  end
  return markup
end

return M
