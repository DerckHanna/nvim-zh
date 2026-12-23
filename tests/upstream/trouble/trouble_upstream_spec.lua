local h = dofile(vim.env.NVIM_ZH_ROOT .. '/tests/support/plugin_helpers.lua')
local check, equal = h.check, h.equal

local trouble_root = assert(vim.env.NVIM_ZH_TEST_TROUBLE, 'missing fixed trouble source')
vim.opt.rtp:prepend(trouble_root)

local zh = require('nvim-zh')
zh.register_adapter_source('trouble', trouble_root)
zh.setup({
  modules = {
    core = { enabled = false },
    ui = { notify = false, prompts = false, echo = false },
    plugins = { auto = true, disabled = {} },
  },
})

local fmt = require('trouble.format')
local util = require('trouble.util')
require('nvim-zh.plugins').setup({ auto = true, lazy_load = false, disabled = {} })

local info = zh.status()
check(info.adapters.trouble and info.adapters.trouble.active, 'trouble adapter active')

local res = fmt.field({
  field = 'severity',
  value = vim.diagnostic.severity.ERROR,
  item = { source = 'diagnostics', severity = vim.diagnostic.severity.ERROR },
  opts = {},
})
equal(res[1].text, '错误', 'real trouble severity translated')

local orig_notify = vim.notify
local got
vim.notify = function(msg) got = msg end
util.notify('No items found')
vim.notify = orig_notify
equal(got, '未找到任何项目', 'real trouble notify translated')

require('nvim-zh.plugins').teardown()
print('TROUBLE_UPSTREAM_SPEC=PASS')
