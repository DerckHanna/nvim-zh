local h = dofile(vim.env.NVIM_ZH_ROOT .. '/tests/support/plugin_helpers.lua')
local check, equal = h.check, h.equal

local nui_root = assert(vim.env.NVIM_ZH_TEST_NUI, 'missing fixed nui source')
local noice_root = assert(vim.env.NVIM_ZH_TEST_NOICE, 'missing fixed noice source')
vim.opt.rtp:prepend(nui_root)
vim.opt.rtp:prepend(noice_root)

local zh = require('nvim-zh')
zh.register_adapter_source('noice', noice_root)
zh.setup({
  modules = {
    core = { enabled = false },
    ui = { notify = true, prompts = false, echo = false },
    plugins = { auto = true, disabled = {} },
  },
})

local noice = require('noice')
local notify_src = require('noice.source.notify')
local seen = {}
local orig_manager_add = require('noice.message.manager').add
require('noice.message.manager').add = function(message)
  seen[#seen + 1] = message:content()
  return orig_manager_add(message)
end
notify_src.enable()
require('nvim-zh.plugins').setup({ auto = true, lazy_load = false, disabled = {} })

check(vim.notify == notify_src.notify, 'noice vim.notify identity preserved')
local info = zh.status()
check(info.ui.notify.active and info.ui.notify.bridged_by == 'noice', 'ui.notify bridged by noice')
check(info.adapters.noice.active, 'noice adapter active')

vim.notify('No information available')
equal(seen[#seen], '没有可用信息', 'real noice notify translated nvim-ui message')

require('nvim-zh.plugins').teardown()
require('noice.message.manager').add = orig_manager_add
print('NOICE_UPSTREAM_SPEC=PASS')
