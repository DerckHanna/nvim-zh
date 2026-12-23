local h = dofile(vim.env.NVIM_ZH_ROOT .. '/tests/support/plugin_helpers.lua')
local check, equal = h.check, h.equal
local adapter = require('nvim-zh.adapters.trouble')

local po_text = table.concat(vim.fn.readfile(
  vim.env.NVIM_ZH_ROOT .. '/translations/po/zh_CN/trouble.po'), '\n')
for _, forbidden in ipairs({ '视窗', '缓存区', '暂存器' }) do
  check(not po_text:find(forbidden, 1, true), 'trouble PO contains forbidden term: ' .. forbidden)
end

local enabled = true
local ctx = {
  enabled = function() return enabled end,
  verify = function() return { kind = 'fixture' }, nil end,
  translate = function(domain, context, text)
    if domain ~= 'trouble' then return text end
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

package.loaded['trouble'] = nil
package.loaded['trouble.format'] = nil
package.loaded['trouble.util'] = nil
adapter.attach(ctx)
equal(package.loaded['trouble'], nil, 'attach forced trouble to load')
equal(adapter.info(ctx).reason, 'not_loaded', 'not_loaded reason')

local fmt_mod = {
  field = function(fctx)
    if fctx.field == 'severity' then
      return { { text = fctx.value, hl = 'DiagnosticError' } }
    end
    return { { text = tostring(fctx.value or ''), hl = 'TroubleText' } }
  end,
}
local notified = {}
local util_mod = {
  notify = function(msg) notified[#notified + 1] = msg end,
}

package.loaded['trouble.format'] = fmt_mod
package.loaded['trouble.util'] = util_mod
adapter.attach(ctx)
check(adapter.info(ctx).active, 'trouble adapter should be active')

local sev = fmt_mod.field({ field = 'severity', value = 'ERROR', opts = {} })
equal(sev[1].text, '错误', 'trouble severity translated')
-- Custom user formatter must not be overridden
local custom_sev = fmt_mod.field({ field = 'severity', value = 'ERROR', opts = { formatters = { severity = function() end } } })
equal(custom_sev[1].text, 'ERROR', 'custom severity formatter preserved')

util_mod.notify('No items found')
equal(notified[1], '未找到任何项目', 'trouble notification translated')

adapter.detach()
equal(fmt_mod.field({ field = 'severity', value = 'ERROR', opts = {} })[1].text, 'ERROR', 'detach restored field')
print('TROUBLE_CONTRACT_SPEC=PASS')
