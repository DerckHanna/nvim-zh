local h = dofile(vim.env.NVIM_ZH_ROOT .. '/tests/support/plugin_helpers.lua')
local check, equal = h.check, h.equal

local orig_notify = vim.notify
local captured = {}
local noice_notify = {
  notify = function(msg, level, opts)
    captured[#captured + 1] = { msg = msg, level = level, opts = opts }
    return { id = #captured }
  end,
}
local hover_seen = {}
local noice_hover = {
  on_hover = function(_, result, _)
    hover_seen[#hover_seen + 1] = result
  end,
}
local health_seen = {}
local noice_health = {
  log = {
    checkhealth = {
      ok = function(msg) health_seen[#health_seen + 1] = msg end,
      warn = function(msg) health_seen[#health_seen + 1] = msg end,
      error = function(msg) health_seen[#health_seen + 1] = msg end,
      info = function(msg) health_seen[#health_seen + 1] = msg end,
    },
  },
}
local noice_mod = {
  enable = function()
    vim.notify = noice_notify.notify
  end,
}

package.loaded['noice'] = noice_mod
package.loaded['noice.source.notify'] = noice_notify
package.loaded['noice.lsp.hover'] = noice_hover
package.loaded['noice.health'] = noice_health

local zh = require('nvim-zh')
zh.setup({ modules = { core = { enabled = false }, ui = { notify = true, prompts = false, echo = false }, plugins = { auto = false } } })
noice_mod.enable()

local adapter = dofile(vim.env.NVIM_ZH_ROOT .. '/translations/adapters/noice.lua')
local ctx = {
  enabled = function() return true end,
  translate = function(domain, context, text)
    return zh.translate({ domain = domain, context = context, msgid = text, formatted = true })
  end,
}
adapter.attach(ctx)

check(vim.notify == noice_notify.notify, 'vim.notify identity with noice.source.notify.notify must be preserved')
local ui_info = require('nvim-zh.ui').info()
check(ui_info.notify.active == true and ui_info.notify.bridged_by == 'noice', 'ui.notify should report bridged_by=noice')

vim.notify('No information available')
equal(captured[#captured].msg, '没有可用信息', 'noice notify bridge translates nvim-ui')
vim.notify('Custom user notification')
equal(captured[#captured].msg, 'Custom user notification', 'unknown notification stays verbatim')

local raw_hover = { contents = { kind = 'markdown', value = '### function `foo`\n\nUser docs' } }
noice_hover.on_hover(nil, raw_hover, { client_id = 999999 })
equal(raw_hover.contents.value, '### function `foo`\n\nUser docs', 'raw hover object must not be mutated')

adapter.detach()
check(vim.notify == noice_notify.notify, 'detach restores noice notify identity')
vim.notify('No information available')
equal(captured[#captured].msg, 'No information available', 'detached noice passes through original')

vim.notify = orig_notify
package.loaded['noice'] = nil
package.loaded['noice.source.notify'] = nil
package.loaded['noice.lsp.hover'] = nil
package.loaded['noice.health'] = nil
print('NOICE_CONTRACT_SPEC=PASS')
