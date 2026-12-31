local helpers = require('helpers')
local loader = helpers.loader
local equal, contains, raises = helpers.equal, helpers.contains, helpers.raises

local typst_pdfua = loader.common('typst-pdfua')

local LABELS = { ['kit-task-done'] = 'Done', ['kit-task-open'] = 'Not "done"' }

local function task_item(mark, text)
  return { pandoc.Plain({ pandoc.Str(mark), pandoc.Space(), pandoc.Str(text) }) }
end

local function typst_of(blocks)
  return pandoc.write(pandoc.Pandoc(blocks), 'typst')
end

local cases = {}

cases['typst-pdfua-task-state'] = function()
  equal(typst_pdfua.task_state(task_item('\u{2612}', 'a')), true, 'done')
  equal(typst_pdfua.task_state(task_item('\u{2610}', 'a')), false, 'open')
  equal(typst_pdfua.task_state(task_item('-', 'a')), nil, 'no task')
  equal(typst_pdfua.task_state({}), nil, 'empty item')
end

cases['typst-pdfua-task-lists-rewrite'] = function()
  local ctx = helpers.ctx(LABELS)
  local list = pandoc.BulletList({ task_item('\u{2612}', 'a'), task_item('\u{2610}', 'b') })
  local text = typst_of(typst_pdfua.task_lists({ list }, nil, ctx))
  contains(text, '#kit-task-list(settings: (:))[', 'list call')
  contains(text, '#kit-task(true, "Done")#h(kit-task-gap)a', 'done box')
  contains(text, '#kit-task(false, "Not \\"done\\"")#h(kit-task-gap)b', 'open box with escaped alt')
  equal(text:find('\u{2610}', 1, true), nil, 'no ballot glyph left')
end

cases['typst-pdfua-task-lists-nested'] = function()
  local ctx = helpers.ctx(LABELS)
  local inner = pandoc.BulletList({ task_item('\u{2610}', 'inner') })
  local outer = pandoc.BulletList({ { pandoc.Plain({ pandoc.Str('\u{2612}'), pandoc.Space(), pandoc.Str('outer') }), inner } })
  local text = typst_of(typst_pdfua.task_lists({ outer }, nil, ctx))
  local _, count = text:gsub('#kit%-task%-list%(', '')
  equal(count, 2, 'both lists rewritten')
end

cases['typst-pdfua-task-lists-plain-list-kept'] = function()
  local ctx = helpers.ctx(LABELS)
  local list = pandoc.BulletList({ { pandoc.Plain({ pandoc.Str('plain') }) } })
  local text = typst_of(typst_pdfua.task_lists({ list }, nil, ctx))
  equal(text:find('kit-task', 1, true), nil, 'plain list unchanged')
end

cases['typst-pdfua-task-lists-mixed'] = function()
  local ctx = helpers.ctx(LABELS)
  local list = pandoc.BulletList({
    { pandoc.Plain({ pandoc.Str('plain') }) },
    task_item('\u{2612}', 'a'),
  })
  local text = typst_of(typst_pdfua.task_lists({ list }, { size = '1em' }, ctx))
  contains(text, '#kit-task(true, "Done", ..(size: 1em)) a', 'task box of a later item, with the settings')
  equal(text:find('\u{2612}', 1, true), nil, 'no ballot glyph left')
  equal(text:find('kit-task-list', 1, true), nil, 'a list with a plain item keeps its bullets')
end

cases['typst-pdfua-task-lists-settings'] = function()
  local ctx = helpers.ctx(LABELS)
  local list = pandoc.BulletList({ task_item('\u{2610}', 'a') })
  local text = typst_of(typst_pdfua.task_lists({ list }, { size = '1em', radius = '0pt' }, ctx))
  contains(text, '#kit-task-list(settings: (size: 1em, radius: 0pt))[', 'settings written')
end

cases['typst-pdfua-task-lists-bad-setting'] = function()
  local ctx = helpers.ctx(LABELS)
  local list = pandoc.BulletList({ task_item('\u{2610}', 'a') })
  raises(function()
    typst_pdfua.task_lists({ list }, { radius = '2pt); #panic("x"' }, ctx)
  end, '[test] the task list radius', 'injection stopped')
  raises(function()
    typst_pdfua.task_lists({ list }, { size = '2px' }, ctx)
  end, 'is not a length', 'unknown unit stopped')
end

cases['typst-pdfua-require-title'] = function()
  local ctx = helpers.ctx()
  typst_pdfua.require_title(pandoc.Meta({ title = pandoc.MetaInlines({ pandoc.Str('T') }) }), ctx)
  raises(function() typst_pdfua.require_title(pandoc.Meta({}), ctx) end, '[test] the document has no title', 'no title')
  raises(function()
    typst_pdfua.require_title(pandoc.Meta({ title = pandoc.MetaInlines({ pandoc.Space() }) }), ctx)
  end, 'set title:', 'blank title')
end

cases['typst-pdfua-fill-title-of-a-book'] = function()
  local meta = pandoc.Meta({ book = { title = pandoc.MetaInlines({ pandoc.Str('B') }) } })
  equal(typst_pdfua.fill_title(meta), true, 'it reports the change')
  equal(pandoc.utils.stringify(meta.title), 'B', 'the document takes the title of the book')
  meta = pandoc.Meta({ title = 'T', book = { title = 'B' } })
  equal(typst_pdfua.fill_title(meta), false, 'its own title wins')
  equal(pandoc.utils.stringify(meta.title), 'T')
  meta = pandoc.Meta({ book = { author = 'A' } })
  equal(typst_pdfua.fill_title(meta), false, 'a book with no title')
  equal(meta.title, nil)
end

cases['typst-pdfua-require-title-does-not-fill'] = function()
  local meta = pandoc.Meta({ book = { title = 'B' } })
  raises(function()
    typst_pdfua.require_title(meta, helpers.ctx())
  end, 'set title:', 'fill_title is the step that reads the book')
  equal(meta.title, nil)
end

return cases
