local h = dofile(vim.env.NVIM_ZH_ROOT .. '/tests/support/plugin_helpers.lua')
local check, equal = h.check, h.equal

local lualine_root = assert(vim.env.NVIM_ZH_TEST_LUALINE, 'missing fixed lualine source')
vim.opt.rtp:prepend(lualine_root)

local zh = require('nvim-zh')
zh.register_adapter_source('lualine', lualine_root)
zh.setup({
  modules = {
    core = { enabled = false },
    ui = { notify = false, prompts = false, echo = false },
    plugins = { auto = true, disabled = {} },
  },
})

local mode_mod = require('lualine.utils.mode')
require('nvim-zh.plugins').setup({ auto = true, lazy_load = false, disabled = {} })

local info = zh.status()
check(info.adapters.lualine and info.adapters.lualine.active, 'lualine adapter active')
equal(mode_mod.get_mode(), '普通', 'real lualine mode translated')
equal(mode_mod.map['n'], 'NORMAL', 'raw lualine Mode.map preserved')

require('nvim-zh.plugins').teardown()
equal(mode_mod.get_mode(), 'NORMAL', 'teardown restored lualine mode')
print('LUALINE_UPSTREAM_SPEC=PASS')
