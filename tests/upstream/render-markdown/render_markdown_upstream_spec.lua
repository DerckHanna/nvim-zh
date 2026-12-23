local h = dofile(vim.env.NVIM_ZH_ROOT .. '/tests/support/plugin_helpers.lua')
local check, equal = h.check, h.equal

local rm_root = assert(vim.env.NVIM_ZH_TEST_RENDER_MARKDOWN, 'missing fixed render-markdown source')
vim.opt.rtp:prepend(rm_root)

local zh = require('nvim-zh')
zh.register_adapter_source('render-markdown', rm_root)
zh.setup({
  modules = {
    core = { enabled = false },
    ui = { notify = false, prompts = false, echo = false },
    plugins = { auto = true, disabled = {} },
  },
})

require('render-markdown').setup({})
local rm_health = require('render-markdown.health')
require('nvim-zh.plugins').setup({ auto = true, lazy_load = false, disabled = {} })

local info = zh.status()
check(info.adapters['render-markdown'] and info.adapters['render-markdown'].active, 'render-markdown adapter active')

local logs = {}
local orig = vim.health
vim.health = {
  start = function(m) logs[#logs + 1] = m end,
  ok = function(m) logs[#logs + 1] = m end,
  warn = function(m) logs[#logs + 1] = m end,
  error = function(m) logs[#logs + 1] = m end,
  info = function(m) logs[#logs + 1] = m end,
}
rm_health.check()
vim.health = orig
check(vim.tbl_contains(logs, 'render-markdown.nvim [版本]'), 'render-markdown health header translated')

require('nvim-zh.plugins').teardown()
print('RENDER_MARKDOWN_UPSTREAM_SPEC=PASS')
