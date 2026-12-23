local h = dofile(vim.env.NVIM_ZH_ROOT .. '/tests/support/plugin_helpers.lua')
local check, equal = h.check, h.equal
local adapter = require('nvim-zh.adapters.lualine')

local enabled = true
local ctx = {
  enabled = function() return enabled end,
  verify = function() return { kind = 'fixture' }, nil end,
  translate = function(domain, context, text)
    if domain ~= 'lualine' then return text end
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

package.loaded['lualine'] = nil
package.loaded['lualine.utils.mode'] = nil
package.loaded['lualine.components.mode'] = nil
adapter.attach(ctx)
equal(package.loaded['lualine'], nil, 'attach forced lualine to load')
equal(adapter.info(ctx).reason, 'not_loaded', 'not_loaded reason')

local cur = 'NORMAL'
local mode_mod = {
  map = { n = 'NORMAL', i = 'INSERT' },
  get_mode = function() return cur end,
}
package.loaded['lualine.utils.mode'] = mode_mod
package.loaded['lualine.components.mode'] = mode_mod.get_mode
adapter.attach(ctx)
check(adapter.info(ctx).active, 'lualine adapter should be active')

equal(mode_mod.get_mode(), '普通', 'NORMAL mode translated')
cur = 'INSERT'
equal(package.loaded['lualine.components.mode'](), '插入', 'cached mode component updated')
equal(mode_mod.map.n, 'NORMAL', 'Mode.map raw table untouched')

adapter.detach()
cur = 'NORMAL'
equal(mode_mod.get_mode(), 'NORMAL', 'detach restored get_mode')
print('LUALINE_CONTRACT_SPEC=PASS')
