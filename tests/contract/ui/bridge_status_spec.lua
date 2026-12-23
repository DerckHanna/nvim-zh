local ui = require('nvim-zh.ui')
local lsp = require('nvim-zh.lsp')

local function check(condition, message)
  if not condition then error(message, 2) end
end

local orig_notify = vim.notify
local orig_select = vim.ui.select
local orig_input = vim.ui.input

require('nvim-zh').setup({
  modules = {
    core = { enabled = false },
    help = { enabled = false },
    ui = { notify = true, prompts = true, echo = false },
    plugins = { auto = false },
    diagnostics = { enabled = false },
    lsp = { messages = true, progress = false, hints = true },
  },
})

local info = ui.info()
check(info.notify.active and info.notify.handler == 'nvim-zh' and info.notify.bridged_by == nil,
  'owned notify should report active nvim-zh handler')
check(info.select.active and info.select.handler == 'nvim-zh', 'owned select should be active')

-- Simulate an external UI taking over vim.notify without a bridge.
local external_notify = function() end
vim.notify = external_notify
info = ui.info()
check(not info.notify.active and info.notify.reason == 'external_override' and info.notify.bridged_by == nil,
  'unbridged external override must report active=false and external_override')

-- Register a bridge for the external notify handler.
local release_bridge = ui.register_bridge('notify', 'noice', function(fn)
  return fn == external_notify
end)
info = ui.info()
check(info.notify.active and info.notify.reason == nil and info.notify.bridged_by == 'noice' and info.notify.handler == 'noice',
  'bridged notify must report active=true, bridged_by=noice, handler=noice')
release_bridge()
info = ui.info()
check(not info.notify.active and info.notify.reason == 'external_override',
  'releasing bridge must immediately restore external_override')

-- Verify translate_notification works while notify is enabled.
check(ui.translate_notification('No information available') == '没有可用信息',
  'translate_notification should translate builtin nvim-ui messages')

-- Verify register_prompt_source routes matching prompts without affecting unmatched ones.
local release_prompt = ui.register_prompt_source({
  id = 'test-prompt-src',
  domain = 'nvim-ui',
  context = 'select',
  matches = function(opts) return type(opts) == 'table' and opts._test_route == true end,
})
local projected = ui.project_select({ prompt = 'Code actions:', _test_route = true })
check(projected.prompt == '代码操作：', 'project_select should translate matched prompt')
release_prompt()

-- Verify LSP message bridge reporting when window/showMessage is externally owned.
local orig_show = vim.lsp.handlers['window/showMessage']
vim.lsp.handlers['window/showMessage'] = function() end
local lsp_info = lsp.info()
check(not lsp_info['window/showMessage'].active, 'externally overridden showMessage should not be active')
local release_msg = lsp.register_message_bridge('window/showMessage', 'noice', function() return true end)
lsp_info = lsp.info()
check(lsp_info['window/showMessage'].active and lsp_info['window/showMessage'].bridged_by == 'noice',
  'bridged window/showMessage must report active=true and bridged_by=noice')
release_msg()
vim.lsp.handlers['window/showMessage'] = orig_show

ui.teardown()
lsp.teardown()
vim.notify = orig_notify
vim.ui.select = orig_select
vim.ui.input = orig_input
print('UI_BRIDGE_STATUS_SPEC=PASS')
