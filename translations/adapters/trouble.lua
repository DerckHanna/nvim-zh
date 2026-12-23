local common = require('nvim-zh.adapters.common')

local M = {}

local DOMAIN = 'trouble'

local state = {
  enabled = false,
  ctx = nil,
  release_source = nil,
  source_error = nil,
  format_generation = nil,
  format_records = {},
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

local function sync_format()
  local current = package.loaded['trouble.format']
  if current ~= state.format_generation then
    if state.format_generation ~= nil then
      common.unwrap(state.format_records, 'field')
    end
    state.format_records = {}
    state.format_generation = current
  end
  if type(current) ~= 'table' or type(current.field) ~= 'function' then return end
  common.wrap(state.format_records, 'field', function()
    return current.field
  end, function(value)
    current.field = value
  end, function(original)
    return function(ctx, ...)
      local result = original(ctx, ...)
      if not surface_enabled('format', 'trouble.format', current)
          or not common.active(state.format_records, 'field')
          or type(ctx) ~= 'table' or type(result) ~= 'table' or #result == 0 then
        return result
      end
      local custom_formatters = type(ctx.opts) == 'table' and ctx.opts.formatters or nil
      if ctx.field == 'message'
          and (not custom_formatters or custom_formatters.message == nil)
          and type(ctx.item) == 'table' and ctx.item.source == 'diagnostics'
          and type(ctx.item.item) == 'table' and type(ctx.item.item.message) == 'string' then
        local translated = require('nvim-zh.diagnostics').format_diagnostic(ctx.item.item)
        if type(translated) == 'string' and translated ~= ctx.item.item.message then
          local copy = {}
          for i, chunk in ipairs(result) do
            if i == 1 and type(chunk) == 'table' and type(chunk.text) == 'string' then
              local c = common.copy(chunk)
              c.text = vim.trim(translated)
              copy[i] = c
            else
              copy[i] = chunk
            end
          end
          return copy
        end
      elseif ctx.field == 'severity'
          and (not custom_formatters or custom_formatters.severity == nil)
          and type(result[1]) == 'table' and type(result[1].text) == 'string' then
        local translated = translate('severity', result[1].text)
        if translated ~= result[1].text then
          local copy = {}
          for i, chunk in ipairs(result) do
            if i == 1 then
              local c = common.copy(chunk)
              c.text = translated
              copy[i] = c
            else
              copy[i] = chunk
            end
          end
          return copy
        end
      end
      return result
    end
  end)
end

local function sync_util()
  local current = package.loaded['trouble.util']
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
      if surface_enabled('notifications', 'trouble.util', current)
          and common.active(state.util_records, 'notify')
          and type(msg) == 'string' then
        msg = translate('ui', msg)
      end
      return original(msg, opts, ...)
    end
  end)
end

local function ensure_source(ctx)
  if state.release_source or type(ctx.register_source) ~= 'function' then return end
  local ok, release = pcall(ctx.register_source, {
    title = 'Trouble',
    domain = DOMAIN,
    context = 'ui',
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
  sync_format()
  sync_util()
end

function M.detach()
  state.enabled = false
  if state.release_source then
    pcall(state.release_source)
    state.release_source = nil
  end
  common.unwrap(state.format_records, 'field')
  state.format_records = {}
  state.format_generation = nil
  common.unwrap(state.util_records, 'notify')
  state.util_records = {}
  state.util_generation = nil
end

function M.signature()
  return table.concat({
    tostring(package.loaded['trouble']),
    tostring(package.loaded['trouble.format']),
    tostring(package.loaded['trouble.util']),
  }, ':')
end

function M.info(ctx)
  local enabled = state.enabled and ctx.enabled()
  local fmt_v, fmt_why = verify('format')
  local ntf_v, ntf_why = verify('notifications')

  local fmt_active = enabled and fmt_v ~= nil and common.active(state.format_records, 'field')
  local ntf_active = enabled and ntf_v ~= nil and common.active(state.util_records, 'notify')

  local reason
  if not enabled then
    reason = 'disabled'
  elseif fmt_active or ntf_active then
    reason = nil
  elseif package.loaded['trouble'] == nil and package.loaded['trouble.format'] == nil
      and package.loaded['trouble.util'] == nil then
    reason = 'not_loaded'
  else
    reason = fmt_why or ntf_why or 'not_loaded'
  end

  return {
    active = fmt_active or ntf_active,
    reason = reason,
    seam = 'trouble.format.field (diagnostics message & severity); trouble.util.notify',
    domain = DOMAIN,
    format = {
      active = fmt_active,
      reason = fmt_v and common.reason(state.format_records, 'field') or fmt_why,
    },
    notifications = {
      active = ntf_active,
      reason = ntf_v and common.reason(state.util_records, 'notify') or ntf_why,
      error = state.source_error,
    },
  }
end

return M
