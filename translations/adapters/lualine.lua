local common = require('nvim-zh.adapters.common')

local M = {}

local DOMAIN = 'lualine'

local state = {
  enabled = false,
  ctx = nil,
  mode_generation = nil,
  mode_records = {},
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

local function sync_mode()
  local current = package.loaded['lualine.utils.mode']
  if current ~= state.mode_generation then
    if state.mode_generation ~= nil then
      common.unwrap(state.mode_records, 'get_mode')
    end
    state.mode_records = {}
    state.mode_generation = current
  end
  if type(current) ~= 'table' or type(current.get_mode) ~= 'function' then return end
  common.wrap(state.mode_records, 'get_mode', function()
    return current.get_mode
  end, function(value)
    current.get_mode = value
  end, function(original)
    return function(...)
      local label = original(...)
      if surface_enabled('mode', 'lualine.utils.mode', current)
          and common.active(state.mode_records, 'get_mode')
          and type(label) == 'string' then
        return translate('mode', label)
      end
      return label
    end
  end)
  -- Also update lualine.components.mode if it already cached get_mode at require time
  local comp = package.loaded['lualine.components.mode']
  local rec = state.mode_records.get_mode
  if rec and comp == rec.original then
    package.loaded['lualine.components.mode'] = rec.wrapper
  end
end

function M.attach(ctx)
  state.ctx = ctx
  state.enabled = true
  sync_mode()
end

function M.detach()
  state.enabled = false
  local rec = state.mode_records.get_mode
  if rec and package.loaded['lualine.components.mode'] == rec.wrapper then
    package.loaded['lualine.components.mode'] = rec.original
  end
  common.unwrap(state.mode_records, 'get_mode')
  state.mode_records = {}
  state.mode_generation = nil
end

function M.signature()
  return table.concat({
    tostring(package.loaded['lualine']),
    tostring(package.loaded['lualine.utils.mode']),
    tostring(package.loaded['lualine.components.mode']),
  }, ':')
end

function M.info(ctx)
  local enabled = state.enabled and ctx.enabled()
  local mode_v, mode_why = verify('mode')
  local mode_active = enabled and mode_v ~= nil and common.active(state.mode_records, 'get_mode')

  local reason
  if not enabled then
    reason = 'disabled'
  elseif mode_active then
    reason = nil
  elseif package.loaded['lualine'] == nil and package.loaded['lualine.utils.mode'] == nil then
    reason = 'not_loaded'
  else
    reason = mode_why or 'not_loaded'
  end

  return {
    active = mode_active,
    reason = reason,
    seam = 'lualine.utils.mode.get_mode (default mode component display only)',
    domain = DOMAIN,
    mode = {
      active = mode_active,
      reason = mode_v and common.reason(state.mode_records, 'get_mode') or mode_why,
    },
  }
end

return M
