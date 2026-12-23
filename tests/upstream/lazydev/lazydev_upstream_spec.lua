local h = dofile(vim.env.NVIM_ZH_ROOT .. '/tests/support/plugin_helpers.lua')
local check, equal = h.check, h.equal

local lazydev_root = assert(vim.env.NVIM_ZH_TEST_LAZYDEV, 'missing fixed lazydev source')
vim.opt.rtp:prepend(lazydev_root)

local zh = require('nvim-zh')
zh.register_adapter_source('lazydev', lazydev_root)
zh.setup({
  modules = {
    core = { enabled = false },
    ui = { notify = false, prompts = false, echo = false },
    plugins = { auto = true, disabled = {} },
  },
})

local util = require('lazydev.util')
require('nvim-zh.plugins').setup({ auto = true, lazy_load = false, disabled = {} })

local info = zh.status()
check(info.adapters.lazydev and info.adapters.lazydev.active, 'lazydev adapter active')

local orig_notify = vim.notify
local got
vim.notify = function(msg) got = msg end
util.notify('Invalid command')
vim.notify = orig_notify
equal(got, '无效命令', 'real lazydev notify translated')

require('nvim-zh.plugins').teardown()
print('LAZYDEV_UPSTREAM_SPEC=PASS')
