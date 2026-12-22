local engine = require('nvim-zh.engine')
local pack = require('nvim-zh.adapters.common').pack
local spec = assert((...), '缺少 dap-view 适配清单')
local ui_source = debug.getinfo(require('nvim-zh.ui').setup, 'S').source
local unpack = table.unpack or unpack

local M = {}
local context
local generations = {}
local configs = setmetatable({}, { __mode = 'k' })
local mappings = setmetatable({}, { __mode = 'k' })
local jump_options = setmetatable({}, { __mode = 'k' })
local executable_evidence = setmetatable({}, { __mode = 'k' })
local scope_frames = setmetatable({}, { __mode = 'k' })
local scope_views = setmetatable({}, { __mode = 'k' })
local scope_fields = {
  'collapsed_scopes', 'line_to_scope_name', 'line_to_variable_path', 'variable_path_is_expanded',
  'variable_path_to_evaluate_name', 'variable_path_to_name', 'variable_path_to_parent_line',
  'variable_path_to_parent_reference', 'variable_path_to_set_variables', 'variable_path_to_value',
}

-- Each substitution is anchored to a unique expression on the indicated line
-- of verified upstream bytes. Run the original rendering and callbacks with
-- localized display operands, including private functions reached by DAP.
local edits = {
  ["dap-view.actions"] = {
    { 77, [=["Failed to create nvim-dap-view buffer"]=],
      [=[dapzh.text("assertion", "Failed to create nvim-dap-view buffer")]=] },
    { 154, [=["Failed to create nvim-dap-view window"]=],
      [=[dapzh.text("assertion", "Failed to create nvim-dap-view window")]=] },
    { 202, [=["No active session"]=],
      [=[dapzh.text("panel_message", "No active session")]=] },
    { 205, [=[#default_message]=],
      [=[vim.fn.strdisplaywidth(default_message)]=] },
    { 253, [=["Can't jump to unconfigured view: " .. view]=],
      [=[dapzh.text("notification", "Can't jump to unconfigured view: %s", view)]=] },
    { 255, [=["Can't jump to disabled view: " .. view]=],
      [=[dapzh.text("notification", "Can't jump to disabled view: %s", view)]=] },
    { 260, [=["Can't jump to view: couldn't find the window"]=],
      [=[dapzh.text("notification", "Can't jump to view: couldn't find the window")]=] },
    { 267, [=["Can't show unconfigured view: " .. view]=],
      [=[dapzh.text("notification", "Can't show unconfigured view: %s", view)]=] },
    { 271, [=["Can't show disabled view: " .. view]=],
      [=[dapzh.text("notification", "Can't show disabled view: %s", view)]=] },
    { 275, [=["Can't show view: couldn't find the window"]=],
      [=[dapzh.text("notification", "Can't show view: couldn't find the window")]=] },
    { 295, [=["Can't navigate within views: couldn't find the window"]=],
      [=[dapzh.text("notification", "Can't navigate within views: couldn't find the window")]=] },
    { 302, [=["Can't navigate within sessions: no session running"]=],
      [=[dapzh.text("notification", "Can't navigate within sessions: no session running")]=] },
    { 313, [=["Can't navigate: couldn't find the current object"]=],
      [=[dapzh.text("notification", "Can't navigate: couldn't find the current object")]=] },
  },
  ["dap-view.breakpoints.actions"] = {
    { 48, [=[prompt = log and "Log Message: " or hit and "Hit Condition: " or "Condition: "]=],
      [=[prompt = log and dapzh.text("prompt", "Log Message: ") or hit and dapzh.text("prompt", "Hit Condition: ") or dapzh.text("prompt", "Condition: ")]=] },
  },
  ["dap-view.breakpoints.view"] = {
    { 42, [=["No breakpoints"]=],
      [=[dapzh.text("panel_message", "No breakpoints")]=] },
    { 87, [=["Separator length must not exceeed 1 character"]=],
      [=[dapzh.text("assertion", "Separator length must not exceeed 1 character")]=] },
    { 143, [=[string.format("Condition: %s", v.condition)]=],
      [=[dapzh.text("panel_message", "Condition: %s", v.condition)]=] },
    { 148, [=[string.format("Log Message: %s", v.log_message)]=],
      [=[dapzh.text("panel_message", "Log Message: %s", v.log_message)]=] },
    { 155, [=[string.format("Hit Condition: %s", v.hit_condition)]=],
      [=[dapzh.text("panel_message", "Hit Condition: %s", v.hit_condition)]=] },
  },
  ["dap-view.complete"] = {
    { 46, [=["completions request failed: " .. err.message]=],
      [=[dapzh.text("notification", "completions request failed: %s", err.message)]=] },
  },
  ["dap-view.console.view"] = {
    { 49, [=["No active session"]=],
      [=[dapzh.text("panel_message", "No active session")]=] },
    { 63, [=["No terminal for the current session"]=],
      [=[dapzh.text("panel_message", "No terminal for the current session")]=] },
    { 228, [=["has active session"]=],
      [=[dapzh.text("assertion", "has active session")]=] },
    { 257, [=["has active session"]=],
      [=[dapzh.text("assertion", "has active session")]=] },
  },
  ["dap-view.exceptions"] = {
    { 60, [=[string.format("Error setting exception breakpoints: %s", tostring(err))]=],
      [=[dapzh.text("notification", "Error setting exception breakpoints: %s", tostring(err))]=] },
  },
  ["dap-view.exceptions.actions"] = {
    { 24, [=["Condition not supported"]=],
      [=[dapzh.text("notification", "Condition not supported")]=] },
    { 33, [=["Condition: "]=],
      [=[dapzh.text("prompt", "Condition: ")]=] },
    { 56, [=["Condition not supported"]=],
      [=[dapzh.text("notification", "Condition not supported")]=] },
  },
  ["dap-view.exceptions.view"] = {
    { 17, [=["No active session"]=],
      [=[dapzh.text("panel_message", "No active session")]=] },
    { 26, [=["Not supported by the debug adapter"]=],
      [=[dapzh.text("panel_message", "Not supported by the debug adapter")]=] },
    { 56, [=[string.format(" (example: %s)", filter.conditionDescription)]=],
      [=[dapzh.text("panel_message", " (example: %s)", filter.conditionDescription)]=] },
    { 58, [=[string.format("Condition: %s", exception_filter_option.condition)]=],
      [=[dapzh.text("panel_message", "Condition: %s", exception_filter_option.condition)]=] },
    { 61, [=[filter.label]=],
      [=[dapzh.exception_label(dap.session(), filter)]=] },
  },
  ["dap-view.guard"] = {
    { 9, [=["No active session"]=],
      [=[dapzh.text("notification", "No active session")]=] },
    { 15, [=["No stopped thread"]=],
      [=[dapzh.text("notification", "No stopped thread")]=] },
  },
  ["dap-view.hover"] = {
    { 39, [=["close"]=],
      [=[dapzh.text("mapping", "close")]=] },
    { 54, [=["toggle"]=],
      [=[dapzh.text("mapping", "toggle")]=] },
    { 60, [=["jump to parent"]=],
      [=[dapzh.text("mapping", "jump to parent")]=] },
    { 76, [=["set value"]=],
      [=[dapzh.text("mapping", "set value")]=] },
  },
  ["dap-view.hover.actions"] = {
    { 20, [=["New value: "]=],
      [=[dapzh.text("prompt", "New value: ")]=] },
    { 40, [=["New value: "]=],
      [=[dapzh.text("prompt", "New value: ")]=] },
    { 92, [=["Nothing to expand"]=],
      [=[dapzh.text("notification", "Nothing to expand")]=] },
  },
  ["dap-view.hover.eval"] = {
    { 13, [=["has active session"]=],
      [=[dapzh.text("assertion", "has active session")]=] },
  },
  ["dap-view.hover.view"] = {
    { 105, [=["has hover"]=],
      [=[dapzh.text("assertion", "has hover")]=] },
    { 106, [=["has hover state"]=],
      [=[dapzh.text("assertion", "has hover state")]=] },
    { 108, [=["has active session"]=],
      [=[dapzh.text("assertion", "has active session")]=] },
  },
  ["dap-view.options.winbar"] = {
    { 27, [=["Couldn't set the buffer for " .. view .. " view"]=],
      [=[dapzh.text("notification", "Couldn't set the buffer for %s view", view)]=] },
    { 56, [=[vim.notify_once("View '" .. view .. "' not found"]=],
      [=[dapzh.notify_once("View '" .. view .. "' not found", dapzh.text("notification", "View '%s' not found", view)]=] },
    { 116, [=[desc = desc]=],
      [=[desc = dapzh.label(setup.config, view, desc)]=] },
    { 176, [=[.. label ..]=],
      [=[.. dapzh.label(setup.config, v, label, true) ..]=] },
  },
  ["dap-view.scopes.actions"] = {
    { 11, [=[local variable_path = state.line_to_variable_path[line]]=],
      [=[local state, current = dapzh.scope_action(state); if not state then return end; local variable_path = state.line_to_variable_path[line]]=] },
    { 22, [=["New value: "]=],
      [=[dapzh.text("prompt", "New value: ")]=] },
    { 26, [=[if value then]=], [=[if value and current() then]=] },
    { 45, [=[local variable_path = state.line_to_variable_path[line]]=],
      [=[local state = dapzh.scope_action(state); if not state then return end; local variable_path = state.line_to_variable_path[line]]=] },
    { 62, [=[local path = state.line_to_variable_path[line]]=],
      [=[local state = dapzh.scope_action(state); if not state then return end; local path = state.line_to_variable_path[line]]=] },
    { 80, [=["Nothing to expand"]=],
      [=[dapzh.text("notification", "Nothing to expand")]=] },
  },
  ["dap-view.scopes.view"] = {
    { 13, 'local session', '' },
    { 27, 'depth, canvas)', 'depth, canvas, session, state, current)' },
    { 29, ' })', ' }); if not current() then return line end' },
    { 52, [=[variable.name]=],
      [=[dapzh.register_name(session, parent_path, variables_reference, variable)]=] },
    { 93, [=[#variable.name]=],
      [=[#variable_name]=] },
    { 102, 'depth + 1, canvas)', 'depth + 1, canvas, session, state, current); if not current() then return line end' },
    { 113, [=["No active session"]=],
      [=[dapzh.text("panel_message", "No active session")]=] },
    { 119, 'session = tmp_session', 'local session = tmp_session' },
    { 123, [=["Session not stopped"]=],
      [=[dapzh.text("panel_message", "Session not stopped")]=] },
    { 133, [=["No scopes for the current frame"]=],
      [=[dapzh.text("panel_message", "No scopes for the current frame")]=] },
    { 148, [=["No eligible scopes returned from adapter"]=],
      [=[dapzh.text("panel_message", "No eligible scopes returned from adapter")]=] },
    { 153, 'local all_scopes_collapsed', 'local owner = state; local state, current, commit = dapzh.scope_render(owner, session, current_frame); local all_scopes_collapsed' },
    { 177, [=[scope.name]=],
      [=[dapzh.scope_name(session, scope)]=] },
    { 188, '1, canvas)', '1, canvas, session, state, current); if not current() then return end' },
    { 208, [=["No variables returned from adapter"]=],
      [=[dapzh.text("panel_message", "No variables returned from adapter")]=] },
    { 212, 'util.set_lines(state.bufnr', 'if not current() then return end; commit(); util.set_lines(owner.bufnr' },
    { 220, 'util.set_lines(state.bufnr', 'util.set_lines(owner.bufnr' },
  },
  ["dap-view.sessions.actions"] = {
    { 12, [=["No session under the cursor"]=],
      [=[dapzh.text("notification", "No session under the cursor")]=] },
  },
  ["dap-view.sessions.view"] = {
    { 47, [=["No active session"]=],
      [=[dapzh.text("panel_message", "No active session")]=] },
  },
  ["dap-view.setup"] = {
    { 3, [=[require("dap-view.config").config]=],
      [=[dapzh.default_config(require("dap-view.config").config)]=] },
    { 7, [=[vim.tbl_deep_extend("force", M.config, config or {})]=],
      [=[dapzh.config(M.config, vim.tbl_deep_extend("force", M.config, config or {}), config)]=] },
  },
  ["dap-view.setup.validate"] = {
    { 23, [=["Unknown auto_toggle option: " .. config.auto_toggle]=],
      [=[dapzh.text("validation", "Unknown auto_toggle option: %s", config.auto_toggle)]=] },
  },
  ["dap-view.setup.validate.util"] = {
    { 23, [=[path .. "." .. err]=],
      [=[dapzh.validation_error(path, err, tbl)]=] },
    { 29, [=[path .. "." .. k .. ": unexpected field found in configuration"]=],
      [=[dapzh.text("validation", "%s.%s: unexpected field found in configuration", path, k)]=] },
  },
  ["dap-view.setup.validate.winbar"] = {
    { 84, [=["There must be at least one section"]=],
      [=[dapzh.text("validation", "There must be at least one section")]=] },
    { 87, [=["Separators table must contain at most 2 elements"]=],
      [=[dapzh.text("validation", "Separators table must contain at most 2 elements")]=] },
    { 91, [=["Default section (" .. default .. ") not listed as one of the sections " .. pretty_sections]=],
      [=[dapzh.text("validation", "Default section (%s) not listed as one of the sections %s", default, pretty_sections)]=] },
  },
  ["dap-view.threads.actions"] = {
    { 29, [=["has active session"]=],
      [=[dapzh.text("assertion", "has active session")]=] },
    { 33, [=["Can only jump to a frame"]=],
      [=[dapzh.text("notification", "Can only jump to a frame")]=] },
    { 43, [=["has session"]=],
      [=[dapzh.text("assertion", "has session")]=] },
    { 48, [=["Feature only available for the JS Debug Adapater"]=],
      [=[dapzh.text("notification", "Feature only available for the JS Debug Adapater")]=] },
    { 60, [=["Thread has no frames"]=],
      [=[dapzh.text("notification", "Thread has no frames")]=] },
    { 69, [=["Can't exclude top caller"]=],
      [=[dapzh.text("notification", "Can't exclude top caller")]=] },
    { 113, [=[string.format("Error setting excluded callers: %s", tostring(err))]=],
      [=[dapzh.text("notification", "Error setting excluded callers: %s", tostring(err))]=] },
    { 122, [=["Can only exclude a frame"]=],
      [=[dapzh.text("notification", "Can only exclude a frame")]=] },
  },
  ["dap-view.threads.keymaps"] = {
    { 24, [=["Filter: "]=],
      [=[dapzh.text("prompt", "Filter: ")]=] },
  },
  ["dap-view.threads.view"] = {
    { 34, [=["No active session"]=],
      [=[dapzh.text("panel_message", "No active session")]=] },
    { 43, [=["No stopped thread"]=],
      [=[dapzh.text("panel_message", "No stopped thread")]=] },
    { 47, [=["Debug adapter returned no threads"]=],
      [=[dapzh.text("panel_message", "Debug adapter returned no threads")]=] },
    { 185, [=["Separator length must not exceeed 1 character"]=],
      [=[dapzh.text("assertion", "Separator length must not exceeed 1 character")]=] },
  },
  ["dap-view.views"] = {
    { 12, [=["has nvim-dap-view window"]=],
      [=[dapzh.text("assertion", "has nvim-dap-view window")]=] },
    { 13, [=["has nvim-dap-view buffer"]=],
      [=[dapzh.text("assertion", "has nvim-dap-view buffer")]=] },
  },
  ["dap-view.views.keymaps"] = {
    { 15, [=["go to next view"]=],
      [=[dapzh.text("mapping", "go to next view")]=] },
    { 21, [=["go to prev view"]=],
      [=[dapzh.text("mapping", "go to prev view")]=] },
    { 27, [=["jump to last view"]=],
      [=[dapzh.text("mapping", "jump to last view")]=] },
    { 33, [=["jump to first view"]=],
      [=[dapzh.text("mapping", "jump to first view")]=] },
    { 38, [=["show help"]=],
      [=[dapzh.text("mapping", "show help")]=] },
  },
  ["dap-view.views.keymaps.help"] = {
    { 15, [=[math.floor(vim.go.columns * 0.4)]=],
      [=[dapzh.help_width(math.floor(vim.go.columns * 0.4))]=] },
    { 23, [=[setup.config.help.border]=],
      [=[dapzh.help_border(setup.config.help.border)]=] },
    { 25, [=["Default Keymaps"]=],
      [=[dapzh.text("help_title", "Default Keymaps")]=] },
    { 84, [=[create_win(math.min(#split_content, vim.o.lines - 3))]=],
      [=[create_win(dapzh.help_height(math.min(#split_content, vim.o.lines - 3)))]=] },
    { 89, [=["close"]=],
      [=[dapzh.text("mapping", "close")]=] },
    { 92, [=[split_content)]=],
      [=[dapzh.help_lines(split_content, help_win))]=] },
  },
  ["dap-view.views.set"] = {
    { 10, [=["has active session"]=],
      [=[dapzh.text("assertion", "has active session")]=] },
    { 20, [=["Failed to set variable " .. name .. " to value " .. value]=],
      [=[dapzh.text("notification", "Failed to set variable %s to value %s", name, value)]=] },
    { 24, [=["Adapter doesn't support `setVariable` request"]=],
      [=[dapzh.text("notification", "Adapter doesn't support `setVariable` request")]=] },
    { 32, [=["has active session"]=],
      [=[dapzh.text("assertion", "has active session")]=] },
    { 34, 'if session.capabilities.supportsSetExpression then',
      'local scope, current = dapzh.scope_action(state); if session.capabilities.supportsSetExpression then' },
    { 42, [=["Failed to set expression " .. expr .. " to value " .. value]=],
      [=[dapzh.text("notification", "Failed to set expression %s to value %s", expr, value)]=] },
    { 43, 'elseif variable_path', 'elseif scope and current() and variable_path' },
    { 46, 'state.variable_path_to_value', 'scope.variable_path_to_value' },
    { 47, 'state.variable_path_to_set_variables', 'scope.variable_path_to_set_variables' },
    { 51, [=["Adapter doesn't support `setExpression` request"]=],
      [=[dapzh.text("notification", "Adapter doesn't support `setExpression` request")]=] },
    { 65, [=["has active session"]=],
      [=[dapzh.text("assertion", "has active session")]=] },
    { 86, [=["Can't set value for " .. variable_name .. " because it lacks an `evaluateName`"]=],
      [=[dapzh.text("notification", "Can't set value for %s because it lacks an `evaluateName`", variable_name)]=] },
    { 92, [=["Adapter lacks support for both `setExpression` and `setVariable` requests"]=],
      [=[dapzh.text("notification", "Adapter lacks support for both `setExpression` and `setVariable` requests")]=] },
  },
  ["dap-view.views.util"] = {
    { 16, [=["File not found: " .. abs_path]=],
      [=[dapzh.text("notification", "File not found: %s", abs_path)]=] },
    { 102, [=[keymaps[k].desc]=],
      [=[dapzh.mapping(keymaps[k])]=] },
  },
  ["dap-view.views.windows"] = {
    { 50, [=["Specify jump behavior: "]=],
      [=[dapzh.text("prompt", "Specify jump behavior: ")]=] },
    { 53, [=[return item.label]=],
      [=[return dapzh.jump_label(item, switchbuf.switchbuf_winfn)]=] },
  },
  ["dap-view.virtual-text"] = {
    { 78, [=["has frame"]=],
      [=[dapzh.text("assertion", "has frame")]=] },
  },
  ["dap-view.watches.actions"] = {
    { 60, [=["No expression under the under cursor"]=],
      [=[dapzh.text("notification", "No expression under the under cursor")]=] },
    { 79, [=["Missing `evaluateName`, can't copy variable"]=],
      [=[dapzh.text("notification", "Missing `evaluateName`, can't copy variable")]=] },
    { 82, [=["No expression or variable under the under cursor"]=],
      [=[dapzh.text("notification", "No expression or variable under the under cursor")]=] },
    { 107, [=["No expression or variable under the under cursor"]=],
      [=[dapzh.text("notification", "No expression or variable under the under cursor")]=] },
    { 136, [=["New value: "]=],
      [=[dapzh.text("prompt", "New value: ")]=] },
    { 171, [=["Expression: "]=],
      [=[dapzh.text("prompt", "Expression: ")]=] },
    { 214, [=["Nothing to expand"]=],
      [=[dapzh.text("notification", "Nothing to expand")]=] },
    { 217, [=["No expression or variable under the under cursor"]=],
      [=[dapzh.text("notification", "No expression or variable under the under cursor")]=] },
  },
  ["dap-view.watches.eval"] = {
    { 9, [=["has active session"]=],
      [=[dapzh.text("assertion", "has active session")]=] },
    { 67, [=["has active session"]=],
      [=[dapzh.text("assertion", "has active session")]=] },
    { 80, [=["Variable " .. expr .. " copied to clipboard"]=],
      [=[dapzh.text("notification", "Variable %s copied to clipboard", expr)]=] },
    { 84, [=["Adapter doesn't support clipboard evaluation"]=],
      [=[dapzh.text("notification", "Adapter doesn't support clipboard evaluation")]=] },
    { 91, [=["has active session"]=],
      [=[dapzh.text("assertion", "has active session")]=] },
  },
  ["dap-view.watches.keymaps"] = {
    { 6, [=["Expression: "]=],
      [=[dapzh.text("prompt", "Expression: ")]=] },
  },
  ["dap-view.watches.view"] = {
    { 85, [=["No expressions"]=],
      [=[dapzh.text("panel_message", "No expressions")]=] },
  },
}

local default_labels = {
  breakpoints = 'Breakpoints', scopes = 'Scopes', exceptions = 'Exceptions', watches = 'Watches',
  threads = 'Threads', repl = 'REPL', sessions = 'Sessions', console = 'Console',
}
local scopes = { Local = true, Static = true, Global = true, Registers = true }
local register_groups = {
  ['General Purpose Registers'] = true,
  ['Floating Point Registers'] = true,
  ['Advanced Vector Extensions'] = true,
}
local exception_labels = { cpp_throw = 'C++: on throw', cpp_catch = 'C++: on catch' }
local codelldb_linux_x64 = '8d714773b3416190bad90c6f5fae46e0d3c106bc3b7778a9547a8eb96cff219e'

local function lookup(kind, msgid, ...)
  local ok, translated, status = pcall(engine.translate, {
    domain = spec.domain, context = kind, msgid = msgid, args = { ... },
  })
  if ok and status == 'translated' then return translated end
  if select('#', ...) > 0 then return string.format(msgid, ...) end
  return msgid
end

local function field(value, key)
  return type(value) == 'table' and rawget(value, key) or nil
end

local function remember_config(previous, merged, supplied)
  local labels = configs[previous]
  if not labels then return merged end
  local explicit = field(field(supplied, 'winbar'), 'base_sections')
  local retained = {}
  for id in pairs(labels) do
    if field(field(explicit, id), 'label') == nil then retained[id] = true end
  end
  configs[merged] = retained
  return merged
end

local function codelldb(session)
  if not session or session.closed or not session.config or session.config.type ~= 'codelldb' then return false end
  local known = executable_evidence[session]
  if known ~= nil then return known end
  executable_evidence[session] = false
  local adapter = session.adapter
  if not adapter then return false end
  local executable = adapter.type == 'executable' and adapter or adapter.executable
  local command = executable and executable.command
  if type(command) ~= 'string' then return false end
  local resolved = command
  if command == 'codelldb' then
    -- A relative search path cannot establish which binary the session spawned.
    for _, path in ipairs(vim.split(vim.env.PATH or '', ':', { plain = true })) do
      if not vim.startswith(path, '/') then return false end
    end
    resolved = vim.fn.exepath(command)
  end
  if not vim.startswith(resolved, '/') then return false end
  local actual = vim.uv.fs_realpath(resolved)
  if not actual or vim.fs.basename(actual) ~= 'codelldb' then return false end
  local ok, bytes = pcall(require('nvim-zh.fs').read, actual, 8 * 1024 * 1024)
  local verified = ok and vim.fn.sha256(bytes) == codelldb_linux_x64
  executable_evidence[session] = verified
  return verified
end

local function notify_once(original, display, ...)
  if original == display then return vim.notify_once(original, ...) end
  local notify, once = vim.notify, vim.notify_once
  local source = type(once) == 'function' and debug.getinfo(once, 'S').source
  if source ~= 'vim/_core/editor' and source ~= ui_source then
    return once(original, ...)
  end

  -- Keep the original key in Neovim's once cache. Replace the display operand
  -- only during its synchronous dispatch, and release the hook before calling
  -- the notification provider so reentrant notifications retain their source.
  local dispatch
  dispatch = function(message, ...)
    local caller = debug.getinfo(2, 'S')
    if message == original and vim.notify == dispatch and caller and caller.source == 'vim/_core/editor' then
      vim.notify = notify
      return notify(display, ...)
    end
    return notify(message, ...)
  end
  vim.notify = dispatch
  local results = pack(pcall(once, original, ...))
  if vim.notify == dispatch then vim.notify = notify end
  if not results[1] then error(results[2], 0) end
  return unpack(results, 2, results.n)
end

local function projector(is_current)
  local function enabled()
    return context and context.enabled() and is_current()
  end
  local function text(kind, msgid, ...)
    if enabled() then return lookup(kind, msgid, ...) end
    if select('#', ...) > 0 then return string.format(msgid, ...) end
    return msgid
  end

  local function focused()
    local dap = package.loaded.dap
    return dap and dap.session()
  end

  local function scope_action(owner)
    local session = focused()
    local frame = session and session.current_frame
    local render = scope_views[owner]
    local function current()
      return (not enabled() or is_current()) and session ~= nil and not session.closed and focused() == session
        and session.current_frame == frame and (not enabled() or scope_views[owner] == render)
    end
    if not enabled() then return owner, current end
    if session and render and render.committed and render.session_id == session.id and render.frame == frame and current() then
      return render.fields, current
    end
  end

  local function scope_render(owner, session, frame)
    local buf, win = owner.bufnr, owner.winnr
    local active = enabled()
    local previous = scope_frames[session]
    local fields = owner
    if active then
      fields = {}
      for _, key in ipairs(scope_fields) do
        fields[key] = previous and previous.frame == frame and vim.deepcopy(previous.fields[key]) or {}
      end
    end
    local render = { session_id = session.id, frame = frame, fields = fields }
    scope_views[owner] = render
    local function current()
      return scope_views[owner] == render and enabled() == active and (not active or is_current())
        and focused() == session and not session.closed and session.current_frame == frame
        and owner.bufnr == buf and owner.winnr == win and vim.api.nvim_win_is_valid(win)
    end
    return fields, current, function()
      render.committed = true
      if active then
        scope_frames[session] = render
        for _, key in ipairs(scope_fields) do owner[key] = fields[key] end
      end
    end
  end

  return {
    text = text,
    scope_action = scope_action,
    scope_render = scope_render,
    notify_once = notify_once,
    default_config = function(config)
      configs[config] = default_labels
      return config
    end,
    config = remember_config,
    label = function(config, id, label, statusline)
      local winbar = config.winbar
      if enabled() and configs[config] and configs[config][id] and label == default_labels[id]
          and not winbar.custom_sections[id] and context.verify('titles') then
        local translated = lookup('section', label)
        return statusline and (translated:gsub('%%', '%%%%')) or translated
      end
      return label
    end,
    mapping = function(mapping)
      local origin = mappings[mapping]
      if origin and origin.current() and origin.desc == mapping.desc and origin.action == mapping.action then
        return text('mapping', origin.desc)
      end
      return mapping.desc
    end,
    jump_label = function(item, options)
      local origin = jump_options[options]
      if item.label == 'custom' or (origin and origin.current() and origin.options[item.label] == item.cb) then
        return text('jump_option', item.label)
      end
      return item.label
    end,
    help_width = function(width)
      return enabled() and math.max(1, math.min(vim.go.columns - 4, math.max(44, width))) or width
    end,
    help_border = function(border)
      if enabled() and border == nil and vim.o.winborder == '' then return 'single' end
      return border
    end,
    help_height = function(height)
      return enabled() and math.max(1, math.min(vim.go.lines - 4, height)) or height
    end,
    help_lines = function(lines, win)
      if not enabled() then return lines end
      vim.wo[win][0].wrap = true
      vim.wo[win][0].linebreak = true
      vim.wo[win][0].breakindent = true
      return vim.tbl_map(function(line) return lookup('help_line', line) end, lines)
    end,
    validation_error = function(path, err, fields)
      local original = path .. '.' .. err
      if not enabled() or type(err) ~= 'string' then return original end
      -- vim.validate raises at its caller. Keep this position and render the
      -- configuration path beside the field name.
      local location, detail = err:match('^(.-validate/util%.lua:11): (.*)$')
      local key, expected, actual = (detail or err):match('^([^:]+): expected ([%a|]+), got (%a+)$')
      local field_spec = key and fields[key]
      if not field_spec or type(field_spec[1]) ~= actual then return original end
      local validator = field_spec[2]
      if type(validator) == 'table' then validator = table.concat(validator, '|') end
      if expected ~= validator then return original end
      local display = lookup('validation', '%s: expected %s, got %s', path .. '.' .. key, expected, actual)
      return location and (display .. ' (' .. location .. ')') or display
    end,
    scope_name = function(session, scope)
      if enabled() and scopes[scope.name] and codelldb(session) then
        return lookup('codelldb_scope', scope.name)
      end
      return scope.name
    end,
    register_name = function(session, parent, reference, variable)
      if enabled() and parent == 'Registers' and register_groups[variable.name] and variable.type == nil
          and variable.variablesReference > 0 and codelldb(session) then
        for _, scope in ipairs(session.current_frame and session.current_frame.scopes or {}) do
          if scope.name == parent and scope.variablesReference == reference then
            return lookup('codelldb_register', variable.name)
          end
        end
      end
      return variable.name
    end,
    exception_label = function(session, filter)
      if enabled() and filter.label == exception_labels[filter.filter] and codelldb(session) then
        for _, capability in ipairs(session.capabilities.exceptionBreakpointFilters or {}) do
          if rawequal(capability, filter) then return lookup('codelldb_exception', filter.label) end
        end
      end
      return filter.label
    end,
  }
end

local function replace(line, before, after)
  local start, finish = line:find(before, 1, true)
  assert(start and not line:find(before, finish + 1, true), 'ambiguous dap-view source projection')
  return line:sub(1, start - 1) .. after .. line:sub(finish + 1)
end

function M.project_source(module, bytes, path, current)
  local lines = vim.split(bytes, '\n', { plain = true })
  local owners, object = {}, nil
  local projection = function()
    if not current() then return false end
    for field, value in pairs(owners) do
      if object[field] ~= value then return false end
    end
    return true
  end
  for _, edit in ipairs(edits[module] or {}) do
    local row, before, after = unpack(edit)
    lines[row] = replace(lines[row], before, after)
  end
  -- A single-line prelude leaves all error locations at upstream line numbers.
  local chunk = assert(loadstring('return function(dapzh, ...) ' .. table.concat(lines, '\n') .. '\nend', '@' .. path))()
  local runtime = projector(projection)
  return function(...)
    object = chunk(runtime, ...)
    for key, value in pairs(object) do
      if type(value) == 'function' then owners[key] = value end
    end
    if module:match('%.keymaps$') then
      for _, mapping in pairs(object) do
        if type(mapping) == 'table' and type(mapping.desc) == 'string' then
          mappings[mapping] = { current = projection, desc = mapping.desc, action = mapping.action }
        end
      end
    elseif module == 'dap-view.views.windows.switchbuf' then
      local options = object.switchbuf_winfn
      jump_options[options] = { current = projection, options = vim.tbl_extend('force', {}, options) }
    end
    generations[module] = projection
    return object
  end
end

function M.attach(ctx) context = ctx end
function M.detach()
  context = nil
  executable_evidence = setmetatable({}, { __mode = 'k' })
  scope_frames = setmetatable({}, { __mode = 'k' })
  scope_views = setmetatable({}, { __mode = 'k' })
end

function M.info(ctx)
  local slots = {}
  local active = false
  for surface, rule in pairs(spec.surfaces) do
    if rule.kind == 'versioned' and ctx.verify(surface) then
      local owned = true
      for module in pairs(rule.modules) do
        if package.loaded[module] and not (generations[module] and generations[module]()) then
          owned = false
          break
        end
      end
      slots[surface] = { active = owned, reason = not owned and 'external_override' or nil }
      active = active or owned
    end
  end
  return { active = active, seam = 'verified source display projections', slots = slots }
end

return M
