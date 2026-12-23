local common = require('nvim-zh.adapters.common')

local M = {}

local DOMAIN = 'noice'
local unpack = table.unpack or unpack

local state = {
  enabled = false,
  ctx = nil,
  noice_generation = nil,
  noice_records = {},
  notify_generation = nil,
  notify_records = {},
  hover_generation = nil,
  hover_records = {},
  message_generation = nil,
  message_records = {},
  health_generation = nil,
  health_records = {},
  release_notify_bridge = nil,
  release_hover_bridge = nil,
  release_message_bridge = nil,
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

local sync_all

local function sync_noice()
  local current = package.loaded['noice']
  if current ~= state.noice_generation then
    if state.noice_generation ~= nil then
      common.unwrap(state.noice_records, 'enable')
    end
    state.noice_records = {}
    state.noice_generation = current
  end
  if type(current) ~= 'table' then return end
  if type(current.enable) == 'function' then
    common.wrap(state.noice_records, 'enable', function()
      return current.enable
    end, function(value)
      current.enable = value
    end, function(original)
      return function(...)
        local results = common.pack(original(...))
        if state.enabled then
          sync_all()
        end
        return unpack(results, 1, results.n)
      end
    end)
  end
end

local function sync_notify()
  local current = package.loaded['noice.source.notify']
  if current ~= state.notify_generation then
    if state.notify_generation ~= nil then
      local rec = state.notify_records.notify
      if rec and vim.notify == rec.wrapper then
        vim.notify = rec.original
      end
      common.unwrap(state.notify_records, 'notify')
    end
    state.notify_records = {}
    state.notify_generation = current
  end
  if type(current) ~= 'table' or type(current.notify) ~= 'function' then return end
  local prev_fn = current.notify
  local was_vim_notify = vim.notify == prev_fn
  common.wrap(state.notify_records, 'notify', function()
    return current.notify
  end, function(value)
    current.notify = value
    -- Keep vim.notify == noice.source.notify.notify so Noice's health checker stays ok.
    if was_vim_notify then
      vim.notify = value
    end
  end, function(original)
    return function(msg, level, opts, ...)
      if surface_enabled('notify', 'noice.source.notify', current)
          and common.active(state.notify_records, 'notify')
          and type(msg) == 'string' and msg ~= '' then
        msg = require('nvim-zh.ui').translate_notification(msg, opts)
      end
      return original(msg, level, opts, ...)
    end
  end)
  if not state.release_notify_bridge then
    local ok, release = pcall(require('nvim-zh.ui').register_bridge, 'notify', 'noice', function(fn)
      local rec = state.notify_records.notify
      return state.enabled and rec ~= nil and fn == rec.wrapper
        and surface_enabled('notify', 'noice.source.notify', state.notify_generation)
    end)
    if ok then state.release_notify_bridge = release end
  end
end

local function sync_hover()
  local current = package.loaded['noice.lsp.hover']
  if current ~= state.hover_generation then
    if state.hover_generation ~= nil then
      common.unwrap(state.hover_records, 'on_hover')
    end
    state.hover_records = {}
    state.hover_generation = current
  end
  if type(current) ~= 'table' or type(current.on_hover) ~= 'function' then return end
  common.wrap(state.hover_records, 'on_hover', function()
    return current.on_hover
  end, function(value)
    current.on_hover = value
  end, function(original)
    return function(err, result, ctx, ...)
      if surface_enabled('lsp_hover', 'noice.lsp.hover', current)
          and common.active(state.hover_records, 'on_hover')
          and type(result) == 'table' and result.contents ~= nil then
        local translated = require('nvim-zh.lsp').translate_hover(result.contents, ctx)
        if translated ~= result.contents then
          local copy = common.copy(result)
          copy.contents = translated
          result = copy
        end
      end
      return original(err, result, ctx, ...)
    end
  end)
  if not state.release_hover_bridge then
    local ok, release = pcall(require('nvim-zh.lsp').register_hover_bridge, 'noice', function()
      return state.enabled and common.active(state.hover_records, 'on_hover')
        and surface_enabled('lsp_hover', 'noice.lsp.hover', state.hover_generation)
    end)
    if ok then state.release_hover_bridge = release end
  end
end

local function sync_message()
  local current = package.loaded['noice.lsp.message']
  if current ~= state.message_generation then
    if state.message_generation ~= nil then
      local rec = state.message_records.on_message
      if rec and vim.lsp.handlers['window/showMessage'] == rec.wrapper then
        vim.lsp.handlers['window/showMessage'] = rec.original
      end
      common.unwrap(state.message_records, 'on_message')
    end
    state.message_records = {}
    state.message_generation = current
  end
  if type(current) ~= 'table' or type(current.on_message) ~= 'function' then return end
  local prev_fn = current.on_message
  local was_handler = vim.lsp.handlers['window/showMessage'] == prev_fn
  common.wrap(state.message_records, 'on_message', function()
    return current.on_message
  end, function(value)
    current.on_message = value
    if was_handler then
      vim.lsp.handlers['window/showMessage'] = value
    end
  end, function(original)
    return function(err, result, ctx, ...)
      if surface_enabled('lsp_hover', 'noice.lsp.message', current)
          and common.active(state.message_records, 'on_message')
          and type(result) == 'table' and type(result.message) == 'string' then
        local client = type(ctx) == 'table' and type(ctx.client_id) == 'number'
          and vim.lsp.get_client_by_id(ctx.client_id) or nil
        if client and client.name == 'clangd'
            and require('nvim-zh.packs').tool_allows('clangd', client, 'window/showMessage', ctx.bufnr) then
          local translated = state.ctx.translate('clangd', 'show_message', result.message)
          if translated ~= result.message then
            local copy = common.copy(result)
            copy.message = translated
            result = copy
          end
        end
      end
      return original(err, result, ctx, ...)
    end
  end)
  if not state.release_message_bridge then
    local ok, release = pcall(require('nvim-zh.lsp').register_message_bridge, 'window/showMessage', 'noice', function()
      local rec = state.message_records.on_message
      return state.enabled and rec ~= nil and vim.lsp.handlers['window/showMessage'] == rec.wrapper
        and surface_enabled('lsp_hover', 'noice.lsp.message', state.message_generation)
    end)
    if ok then state.release_message_bridge = release end
  end
end

local function sync_health()
  local current = package.loaded['noice.health']
  if current ~= state.health_generation then
    if state.health_generation ~= nil then
      for _, key in ipairs({ 'ok', 'warn', 'error', 'info' }) do
        common.unwrap(state.health_records, key)
      end
    end
    state.health_records = {}
    state.health_generation = current
  end
  if type(current) ~= 'table' or type(current.log) ~= 'table' or type(current.log.checkhealth) ~= 'table' then
    return
  end
  local logger = current.log.checkhealth
  for _, key in ipairs({ 'ok', 'warn', 'error', 'info' }) do
    if type(logger[key]) == 'function' then
      common.wrap(state.health_records, key, function()
        return logger[key]
      end, function(value)
        logger[key] = value
      end, function(original)
        return function(msg, ...)
          if surface_enabled('health', 'noice.health', current)
              and common.active(state.health_records, key)
              and type(msg) == 'string' then
            local formatted = select('#', ...) > 0 and msg:format(...) or msg
            return original(translate('health', formatted))
          end
          return original(msg, ...)
        end
      end)
    end
  end
end

sync_all = function()
  sync_noice()
  sync_notify()
  sync_hover()
  sync_message()
  sync_health()
end

function M.attach(ctx)
  state.ctx = ctx
  state.enabled = true
  sync_all()
end

function M.detach()
  state.enabled = false
  if state.release_notify_bridge then
    pcall(state.release_notify_bridge)
    state.release_notify_bridge = nil
  end
  if state.release_hover_bridge then
    pcall(state.release_hover_bridge)
    state.release_hover_bridge = nil
  end
  if state.release_message_bridge then
    pcall(state.release_message_bridge)
    state.release_message_bridge = nil
  end
  common.unwrap(state.noice_records, 'enable')
  state.noice_records = {}
  state.noice_generation = nil
  local notify_rec = state.notify_records.notify
  if notify_rec and vim.notify == notify_rec.wrapper then
    vim.notify = notify_rec.original
  end
  common.unwrap(state.notify_records, 'notify')
  state.notify_records = {}
  state.notify_generation = nil
  common.unwrap(state.hover_records, 'on_hover')
  state.hover_records = {}
  state.hover_generation = nil
  local msg_rec = state.message_records.on_message
  if msg_rec and vim.lsp.handlers['window/showMessage'] == msg_rec.wrapper then
    vim.lsp.handlers['window/showMessage'] = msg_rec.original
  end
  common.unwrap(state.message_records, 'on_message')
  state.message_records = {}
  state.message_generation = nil
  for _, key in ipairs({ 'ok', 'warn', 'error', 'info' }) do
    common.unwrap(state.health_records, key)
  end
  state.health_records = {}
  state.health_generation = nil
end

function M.signature()
  return table.concat({
    tostring(package.loaded['noice']),
    tostring(package.loaded['noice.source.notify']),
    tostring(package.loaded['noice.lsp.hover']),
    tostring(package.loaded['noice.lsp.message']),
    tostring(package.loaded['noice.health']),
  }, ':')
end

function M.info(ctx)
  local enabled = state.enabled and ctx.enabled()
  local notify_verified, notify_why = verify('notify')
  local hover_verified, hover_why = verify('lsp_hover')
  local health_verified, health_why = verify('health')

  local notify_active = enabled and notify_verified ~= nil and common.active(state.notify_records, 'notify')
  local hover_active = enabled and hover_verified ~= nil and (
    common.active(state.hover_records, 'on_hover')
    or common.active(state.message_records, 'on_message')
  )
  local health_active = enabled and health_verified ~= nil and common.active(state.health_records, 'ok')

  local reason
  if not enabled then
    reason = 'disabled'
  elseif notify_active or hover_active or health_active then
    reason = nil
  elseif package.loaded['noice'] == nil and package.loaded['noice.source.notify'] == nil
      and package.loaded['noice.lsp.hover'] == nil and package.loaded['noice.health'] == nil then
    reason = 'not_loaded'
  else
    reason = notify_why or hover_why or health_why or 'not_loaded'
  end

  return {
    active = notify_active or hover_active or health_active,
    reason = reason,
    seam = 'noice.source.notify.notify; noice.lsp.hover.on_hover; noice.lsp.message.on_message; noice.health.check',
    domain = DOMAIN,
    notify = {
      active = notify_active,
      reason = notify_verified and common.reason(state.notify_records, 'notify') or notify_why,
    },
    lsp_hover = {
      active = hover_active,
      reason = hover_verified and common.reason(state.hover_records, 'on_hover') or hover_why,
    },
    health = {
      active = health_active,
      reason = health_verified and common.reason(state.health_records, 'ok') or health_why,
    },
  }
end

return M
