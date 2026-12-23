local h = dofile(vim.env.NVIM_ZH_ROOT .. '/tests/support/plugin_helpers.lua')
local check, equal = h.check, h.equal
local adapter = require('nvim-zh.adapters.lazydev')

local enabled = true
local ctx = {
  enabled = function() return enabled end,
  verify = function() return { kind = 'fixture' }, nil end,
  translate = function(domain, context, text)
    if domain ~= 'lazydev' then return text end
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

package.loaded['lazydev'] = nil
package.loaded['lazydev.util'] = nil
adapter.attach(ctx)
equal(adapter.info(ctx).reason, 'not_loaded', 'not_loaded reason')

local msgs = {}
local util_mod = { notify = function(m) msgs[#msgs + 1] = m end }
package.loaded['lazydev.util'] = util_mod
adapter.attach(ctx)
check(adapter.info(ctx).active, 'lazydev adapter should be active')

util_mod.notify('Invalid command')
equal(msgs[1], '无效命令', 'lazydev notification translated')

adapter.detach()
util_mod.notify('Invalid command')
equal(msgs[2], 'Invalid command', 'detach restored lazydev notify')
print('LAZYDEV_CONTRACT_SPEC=PASS')
