local h = dofile(vim.env.NVIM_ZH_ROOT .. '/tests/support/plugin_helpers.lua')
local check, equal = h.check, h.equal
local adapter = require('nvim-zh.adapters.render_markdown')

local enabled = true
local ctx = {
  enabled = function() return enabled end,
  verify = function() return { kind = 'fixture' }, nil end,
  translate = function(domain, context, text)
    if domain ~= 'render-markdown' then return text end
    return require('nvim-zh.adapters.common').translate(domain, context, text)
  end,
}

require('nvim-zh').setup({
  modules = {
    core = { enabled = false },
    ui = { notify = false, prompts = false, echo = false },
    plugins = { auto = false, disabled = {} },
  },
})

package.loaded['render-markdown.health'] = nil
adapter.attach(ctx)
equal(adapter.info(ctx).reason, 'not_loaded', 'not_loaded reason')

local logs = {}
local orig_health = vim.health
vim.health = {
  start = function(m) logs[#logs + 1] = 'start:' .. m end,
  ok = function(m) logs[#logs + 1] = 'ok:' .. m end,
  warn = function(m) logs[#logs + 1] = 'warn:' .. m end,
  error = function(m) logs[#logs + 1] = 'error:' .. m end,
  info = function(m) logs[#logs + 1] = 'info:' .. m end,
}

local health_mod = {
  check = function()
    vim.health.start('render-markdown.nvim [versions]')
    vim.health.ok('parser: installed')
    vim.health.ok('highlighter: enabled')
  end,
}
package.loaded['render-markdown.health'] = health_mod
adapter.attach(ctx)
check(adapter.info(ctx).active, 'render-markdown adapter should be active')

health_mod.check()
equal(logs[1], 'start:render-markdown.nvim [版本]', 'health start translated')
equal(logs[2], 'ok:解析器：已安装', 'health parser translated')
equal(logs[3], 'ok:高亮器：已启用', 'health highlighter translated')

adapter.detach()
logs = {}
health_mod.check()
equal(logs[2], 'ok:parser: installed', 'detach restored health check')
vim.health = orig_health
print('RENDER_MARKDOWN_CONTRACT_SPEC=PASS')
