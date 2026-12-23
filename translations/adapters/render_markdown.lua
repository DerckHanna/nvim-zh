local common = require('nvim-zh.adapters.common')

local M = {}

local DOMAIN = 'render-markdown'
local unpack = table.unpack or unpack

local state = {
  enabled = false,
  ctx = nil,
  health_generation = nil,
  health_records = {},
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

local function sync_health()
  local current = package.loaded['render-markdown.health']
  if current ~= state.health_generation then
    if state.health_generation ~= nil then
      common.unwrap(state.health_records, 'check')
    end
    state.health_records = {}
    state.health_generation = current
  end
  if type(current) ~= 'table' or type(current.check) ~= 'function' then return end
  common.wrap(state.health_records, 'check', function()
    return current.check
  end, function(value)
    current.check = value
  end, function(original)
    return function(...)
      if not surface_enabled('health', 'render-markdown.health', current)
          or not common.active(state.health_records, 'check')
          or type(vim.health) ~= 'table' then
        return original(...)
      end
      local previous = vim.health
      local proxy = setmetatable({}, { __index = previous })
      for _, method in ipairs({ 'start', 'ok', 'warn', 'error', 'info' }) do
        local original_method = previous[method]
        if type(original_method) == 'function' then
          proxy[method] = function(message, ...)
            return original_method(translate('health', message), ...)
          end
        end
      end
      vim.health = proxy
      local results = common.pack(pcall(original, ...))
      if vim.health == proxy then vim.health = previous end
      if not results[1] then error(results[2], 0) end
      return unpack(results, 2, results.n)
    end
  end)
end

function M.attach(ctx)
  state.ctx = ctx
  state.enabled = true
  sync_health()
end

function M.detach()
  state.enabled = false
  common.unwrap(state.health_records, 'check')
  state.health_records = {}
  state.health_generation = nil
end

function M.signature()
  return tostring(package.loaded['render-markdown.health'])
end

function M.info(ctx)
  local enabled = state.enabled and ctx.enabled()
  local health_v, health_why = verify('health')
  local health_active = enabled and health_v ~= nil and common.active(state.health_records, 'check')

  local reason
  if not enabled then
    reason = 'disabled'
  elseif health_active then
    reason = nil
  elseif package.loaded['render-markdown.health'] == nil then
    reason = 'not_loaded'
  else
    reason = health_why or 'not_loaded'
  end

  return {
    active = health_active,
    reason = reason,
    seam = 'render-markdown.health.check',
    domain = DOMAIN,
    health = {
      active = health_active,
      reason = health_v and common.reason(state.health_records, 'check') or health_why,
    },
  }
end

return M
