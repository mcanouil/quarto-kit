--- Run one unit test file: `quarto pandoc lua tests/run-unit.lua <file>`.
--- The file returns a table of named cases, and a case passes when it returns
--- without raising. Each file runs in its own process, so a test that replaces
--- a global cannot change the next file.
---
--- @license MIT
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil

local file = assert(arg and arg[1], 'give a unit test file')
package.path = pandoc.path.join({ pandoc.path.directory(file), '?.lua' }) .. ';' .. package.path

local cases = dofile(file)
local names = {}
for name in pairs(cases) do
  names[#names + 1] = name
end
table.sort(names)
assert(#names > 0, file .. ' returned no case')

local failed = 0
for _, name in ipairs(names) do
  local ok, err = pcall(cases[name])
  io.stdout:write(ok and 'ok - ' or 'not ok - ', name, '\n')
  if not ok then
    failed = failed + 1
    io.stdout:write('  ', (tostring(err):gsub('\n', '\n  ')), '\n')
  end
end
os.exit(failed == 0 and 0 or 1, true)
