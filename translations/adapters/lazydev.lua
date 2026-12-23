local common = require('nvim-zh.adapters.common')

local M = {}

local DOMAIN = 'lazydev'

local state = {
  enabled = false,
  ctx = nil,
  release_source = nil,
  source_error = nil,
  util_generation = nil,
  util_records = {},
}

local function translate(context, text)
  if type(state.ctx) ~= 'table' or type(text) ~= 'string' or text == '' then return text end
  return state.ctx.translate(DOMAIN, context, text)
end

local function verify(surface)
  local ctx = state.ctx
  if type(ctx) ~= 'table' then return nil, 'not_loaded' end
  if type(ctx.verify) ~= 'function' then return { kind = 'offline' }, nil end
  return ctx.verify(surface)
end

local function surface_enabled(surface, module_name, generation)
  return state.enabled and state.ctx and state.ctx.enabled()
    and generation ~= nil and rawequal(package.loaded[module_name], generation)
    and verify(surface) ~= nil
end

local function sync_util()
  local current = package.loaded['lazydev.util']
  if current ~= state.util_generation then
    if state.util_generation ~= nil then
      common.unwrap(state.util_records, 'notify')
    end
    state.util_records = {}
    state.util_generation = current
  end
  if type(current) ~= 'table' or type(current.notify) ~= 'function' then return end
  common.wrap(state.util_records, 'notify', function()
    return current.notify
  end, function(value)
    current.notify = value
  end, function(original)
    return function(msg, opts, ...)
      if surface_enabled('notifications', 'lazydev.util', current)
          and common.active(state.util_records, 'notify')
          and type(msg) == 'string' then
        msg = translate('notification', msg)
      end
      return original(msg, opts, ...)
    end
  end)
end

local function ensure_source(ctx)
  if state.release_source or type(ctx.register_source) ~= 'function' then return end
  local ok, release = pcall(ctx.register_source, {
    title = 'lazydev.nvim',
    domain = DOMAIN,
    context = 'notification',
  })
  if ok then
    state.release_source = release
    state.source_error = nil
  else
    state.source_error = tostring(release)
  end
end

function M.attach(ctx)
  state.ctx = ctx
  state.enabled = true
  ensure_source(ctx)
  sync_util()
end

function M.detach()
  state.enabled = false
  if state.release_source then
    pcall(state.release_source)
    state.release_source = nil
  end
  common.unwrap(state.util_records, 'notify')
  state.util_records = {}
  state.util_generation = nil
end

function M.signature()
  return table.concat({
    tostring(package.loaded['lazydev']),
    tostring(package.loaded['lazydev.util']),
  }, ':')
end

function M.info(ctx)
  local enabled = state.enabled and ctx.enabled()
  local ntf_v, ntf_why = verify('notifications')
  local ntf_active = enabled and ntf_v ~= nil and common.active(state.util_records, 'notify')

  local reason
  if not enabled then
    reason = 'disabled'
  elseif ntf_active then
    reason = nil
  elseif package.loaded['lazydev'] == nil and package.loaded['lazydev.util'] == nil then
    reason = 'not_loaded'
  else
    reason = ntf_why or 'not_loaded'
  end

  return {
    active = ntf_active,
    reason = reason,
    seam = 'lazydev.util.notify; vim.notify:title=lazydev.nvim',
    domain = DOMAIN,
    notifications = {
      active = ntf_active,
      reason = ntf_v and common.reason(state.util_records, 'notify') or ntf_why,
      error = state.source_error,
    },
  }
end

return M
