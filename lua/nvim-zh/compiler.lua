local M = {}
local match_message = require('nvim-zh.tool_message').match_message
local catalog = require('nvim-zh.catalog')
local engine = require('nvim-zh.engine')
local packs = require('nvim-zh.packs')
local lists = require('nvim-zh.list_display')
local config = {}
local group
local builds, pending = {}, {}
local probes = {}
local generation = 0
local levels = { e = 'error', w = 'warning', n = 'note', i = 'info', f = 'error', r = 'remark' }
local free_codes = {
  ['-W#warnings'] = true, ['-W#pragma-messages'] = true, ['-Wuser-defined-warnings'] = true,
  ['-Wapinotes'] = true, ['-Wsource-mgr'] = true, ['-Winline-asm'] = true,
}
local domains = { clang = 'clang', ['clang++'] = 'clang', ['clang-tidy'] = 'clang-tidy' }
local workflow_bins = { ctest = 'ctest', cmake = 'cmake', gcc = 'gcc', ['g++'] = 'gcc' }
local workflow_compilers = { ['nvim-zh-ctest'] = 'ctest', ['nvim-zh-sanitizer'] = 'sanitizer' }

local function parse_simple_argv(command)
  if command:find('[;&|$<>`\r\n\\]') then return end
  local args = {}
  while command ~= '' do
    local arg, next_arg = command:match('^"([^"]*)"%f[%s%z]()')
    if not arg then arg, next_arg = command:match("^'([^']*)'%f[%s%z]()") end
    if not arg then arg, next_arg = command:match('^([^%s\'"]+)%f[%s%z]()') end
    if not arg then return end
    args[#args + 1] = arg
    command = vim.trim(command:sub(next_arg))
  end
  local executable = args[1]
  if not executable or executable == '' then return end
  return executable, vim.fs.basename(executable), args
end

-- Only recognize direct invocations with simple shell arguments. Do not infer
-- which tool produced a recipe's output from a buffer-local compiler setting.
local function direct_command(command)
  local executable, name, args = parse_simple_argv(command)
  if name and domains[name] then return domains[name], executable, name, args end
end

local function workflow_tool(command, current_compiler)
  if type(current_compiler) == 'string' and workflow_compilers[current_compiler] then
    return workflow_compilers[current_compiler]
  end
  local _, name = parse_simple_argv(command)
  if name and workflow_bins[name] then return workflow_bins[name] end
end

local function tr_exact(ctx, msgid)
  local text, status = engine.translate({ domain = 'nvim-ui', context = ctx, msgid = msgid, formatted = false, observe = false })
  if status == 'translated' then return text end
end

local function tr_formatted(ctx, text)
  local out, status = engine.translate({ domain = 'nvim-ui', context = ctx, msgid = text, formatted = true, observe = false })
  if status == 'translated' then return out end
end

local SANITIZER_CATEGORIES = {
  'AddressSanitizer: heap-buffer-overflow',
  'AddressSanitizer: stack-buffer-overflow',
  'AddressSanitizer: heap-use-after-free',
  'AddressSanitizer: global-buffer-overflow',
  'AddressSanitizer: SEGV on unknown address',
  'LeakSanitizer: detected memory leaks',
  'ThreadSanitizer: data race',
  'ThreadSanitizer: lock-order-inversion',
  'ThreadSanitizer: thread leak',
}

local UBSAN_CATEGORIES = {
  { full = 'runtime error: signed integer overflow', short = 'signed integer overflow' },
  { full = 'runtime error: division by zero', short = 'division by zero' },
  { full = 'runtime error: member access within null pointer', short = 'member access within null pointer' },
}

local function project_sanitizer(text)
  local trimmed = vim.trim(text)
  for _, cat in ipairs(SANITIZER_CATEGORIES) do
    local s, e = text:find(cat, 1, true)
    if s then
      local zh = tr_exact('sanitizer', cat)
      if zh then
        local out = text:sub(1, s - 1) .. zh .. text:sub(e + 1)
        out = out:gsub('^SUMMARY: ', function()
          local pref = tr_formatted('sanitizer', 'SUMMARY: ' .. cat)
          return pref and (pref:match('^(.-)' .. vim.pesc(zh)) or '摘要：') or 'SUMMARY: '
        end)
        return out
      end
    end
  end
  for _, cat in ipairs(UBSAN_CATEGORIES) do
    local s, e = text:find(cat.full, 1, true)
    if not s then
      local trimmed_start = text:find(cat.short, 1, true)
      if trimmed_start == 1 or (trimmed_start and text:sub(1, trimmed_start - 1):match('^%s*$')) then
        s, e = trimmed_start, trimmed_start + #cat.short - 1
      end
    end
    if s then
      local zh = tr_exact('sanitizer', cat.full)
      if zh then return text:sub(1, s - 1) .. zh .. text:sub(e + 1) end
    end
  end
  local idx_val, rest = text:match('runtime error: index ([^ ]+) out of bounds(.*)$')
  local idx_needle = 'runtime error: index '
  if not idx_val then
    idx_val, rest = text:match('^%s*index ([^ ]+) out of bounds(.*)$')
    idx_needle = 'index '
  end
  if idx_val then
    local zh = tr_exact('sanitizer', 'runtime error: index out of bounds')
    if zh then
      local s = text:find(idx_needle, 1, true)
      return text:sub(1, s - 1) .. zh .. '（索引 ' .. idx_val .. '）' .. rest
    end
  end
  if vim.startswith(trimmed, 'SUMMARY: ') then
    local translated = tr_formatted('sanitizer', trimmed)
    if translated then return translated end
  end
end

local function project_ctest(text)
  local trimmed = vim.trim(text)
  local direct = tr_exact('ctest', trimmed) or tr_formatted('ctest', trimmed)
  if direct then return direct end
  local pre, status, post = text:match('^(%s*%d+/%d+%s+Test #%d+: .-%s+%.+%s+)(Passed)(%s+[%d.]+ sec)$')
  if pre then
    local zh = tr_exact('ctest', status)
    if zh then return pre .. zh .. post end
  end
  local fpre, fstatus, fpost = text:match('^(%s*%d+/%d+%s+Test #%d+: .-%s+%.+%*%*%*)(Failed)(%s+[%d.]+ sec)$')
  if not fpre then fpre, fstatus, fpost = text:match('^(%s*%d+/%d+%s+Test #%d+: .-%s+%.+%*%*%*)(Timeout)(%s+[%d.]+ sec)$') end
  if not fpre then fpre, fstatus, fpost = text:match('^(%s*%d+/%d+%s+Test #%d+: .-%s+%.+%*%*%*)(Skipped)(%s+[%d.]+ sec)$') end
  if not fpre then fpre, fstatus, fpost = text:match('^(%s*%d+/%d+%s+Test #%d+: .-%s+%.+%*%*%*)(Not Run)(%s+[%d.]+ sec)$') end
  if fpre then
    local zh = tr_exact('ctest', fstatus)
    if zh then return fpre .. zh .. fpost end
  end
  local lpre, lstatus, lpost = text:match('^(%s*%d+%s+%-%s+.+%s+%()(Failed)(%))$')
  if not lpre then lpre, lstatus, lpost = text:match('^(%s*%d+%s+%-%s+.+%s+%()(Timeout)(%))$') end
  if not lpre then lpre, lstatus, lpost = text:match('^(%s*%d+%s+%-%s+.+%s+%()(Skipped)(%))$') end
  if not lpre then lpre, lstatus, lpost = text:match('^(%s*%d+%s+%-%s+.+%s+%()(Not Run)(%))$') end
  if lpre then
    local zh = tr_exact('ctest', lstatus)
    if zh then return lpre .. zh .. lpost end
  end
  return project_sanitizer(text)
end

local function project_cmake(text)
  local trimmed = vim.trim(text)
  local dash, body = trimmed:match('^(%-%- )(.+)$')
  local target = body or trimmed
  local prefix_out = dash or ''
  local direct = tr_exact('cmake', target) or tr_formatted('cmake', target)
  if direct then return prefix_out .. direct end
  for _, prefix in ipairs({ 'Configuring done', 'Generating done' }) do
    if vim.startswith(target, prefix .. ' (') then
      local zh = tr_exact('cmake', prefix)
      if zh then return prefix_out .. zh .. target:sub(#prefix + 1) end
    end
  end
end

local function project_gcc(text)
  local trimmed = vim.trim(text)
  for _, prefix in ipairs({ 'fatal error:', 'error:', 'warning:', 'note:' }) do
    if vim.startswith(trimmed, prefix .. ' ') then
      local zh = tr_exact('compiler', prefix)
      if zh then return zh .. ' ' .. trimmed:sub(#prefix + 2) end
    end
  end
end

local function project_workflow_text(tool, text)
  if type(text) ~= 'string' or text == '' then return nil end
  if tool == 'ctest' then return project_ctest(text) end
  if tool == 'cmake' then return project_cmake(text) end
  if tool == 'sanitizer' then return project_sanitizer(text) end
  if tool == 'gcc' then return project_gcc(text) end
end

local function inspect_workflow_items(items, tool)
  local result = {}
  for index, item in ipairs(items) do
    local projected = project_workflow_text(tool, item.text)
    if projected and projected ~= item.text then
      result[index] = { raw_text = item.text, text = projected, tool = tool, reason = 'translated' }
    else
      result[index] = { raw_text = item.text, text = item.text, tool = tool, reason = 'unclassified_output' }
    end
  end
  return result
end

local function fingerprint(path)
  local stat = vim.uv.fs_stat(path)
  if not stat or stat.type ~= 'file' then return end
  return table.concat({ stat.dev, stat.ino, stat.size, stat.mtime.sec, stat.mtime.nsec,
    stat.ctime.sec, stat.ctime.nsec }, ':')
end

local function window_cwd(win)
  local tab, number = unpack(vim.fn.win_id2tabwin(win))
  if tab ~= 0 and number ~= 0 then return vim.fn.getcwd(number, tab) end
end

local function tool_path(executable, cwd)
  local path
  if not cwd or cwd == vim.uv.cwd() then
    path = vim.fn.exepath(executable)
    if path == '' then return end
    path = vim.fs.abspath(path)
  else
    for _, dir in ipairs(vim.split(vim.env.PATH or '', ':', { plain = true })) do
      local prefix = vim.startswith(dir, '/') and dir or vim.fs.joinpath(cwd, dir)
      local candidate = vim.fs.joinpath(prefix, executable)
      if vim.fn.executable(candidate) == 1 then path = candidate; break end
    end
  end
  if path then return path, fingerprint(path) end
end

function M.identity(executable, win)
  local cwd = win and window_cwd(win)
  if win and not cwd then return end
  local path, key = tool_path(executable, cwd)
  local cached = path and probes[path]
  if cached and cached.key == key then return cached.identity end
end

local function probe(path, key, name, done)
  if not key then done(); return end
  local cached = probes[path]
  if cached and cached.key == key then
    if cached.pending then cached.pending[#cached.pending + 1] = done else done(cached.identity) end
    return
  end
  local entry = { key = key, pending = { done } }
  probes[path] = entry
  local results, remaining = {}, 2
  local function received(kind, result)
    results[kind] = result
    remaining = remaining - 1
    if remaining ~= 0 then return end
    local pending = entry.pending
    entry.pending = nil
    if probes[path] == entry and key == fingerprint(path) then
      local version, hash = results.version, results.hash
      local pattern = name == 'clang-tidy' and 'LLVM version (%d+%.%d+%.%d+)' or '^clang version (%d+%.%d+%.%d+)'
      entry.identity = { executable = name, version = version.code == 0 and version.stdout:match(pattern) or nil,
        sha256 = hash.code == 0 and hash.stdout:match('^(%x+)') or nil, path = path, key = key }
    end
    for _, callback in ipairs(pending) do
      callback(entry.identity)
    end
  end
  local function run(kind, argv)
    local ok = pcall(vim.system, argv, { text = true, timeout = 2500 }, vim.schedule_wrap(function(result)
      received(kind, result)
    end))
    if not ok then received(kind, { code = -1 }) end
  end
  run('version', { path, '--version' })
  run('hash', { 'sha256sum', '--', path })
end

local function split(text, domain)
  local body, code = text:match('^(.*) %[(.-)%]$')
  if code and (domain == 'clang' and code:match('^%-W[%w_#%-,]+$')
    or domain == 'clang-tidy' and code:match('^[%w_%-%.]+%-[%w_%-%.]+$')) then
    return body, code
  end
  return text
end

local function classify(body, level)
  local prefix = body:match('^(fatal error: )') or body:match('^(error: )') or body:match('^(warning: )')
    or body:match('^(note: )') or body:match('^(remark: )')
  if prefix then return body:sub(#prefix + 1), prefix:match('^(.-):'), prefix end
  return body, level, ''
end

local function loose_item(item)
  return item.bufnr == 0 and item.lnum == 0 and item.type == ''
end

local function source_line(items, index, line)
  for i = index + 1, #items do
    local row = items[i]
    if not loose_item(row) then break end
    local number, snippet = row.text:match('^%s+(%d+) | (.*)$')
    if not number then break end
    if tonumber(number) == line then return snippet end
  end
end

local function continuation(line)
  return line:match('^(.-)\\%s*$') or line:match('^(.-)%?%?/%s*$')
end

local function source_guard(item, files, bounds, snippet, tabstop)
  if item.bufnr == 0 or item.lnum == 0 then return 'unverified_location' end
  local file = files[item.bufnr]
  if file == nil then
    local path = vim.api.nvim_buf_get_name(item.bufnr)
    local stat = vim.uv.fs_stat(path)
    local ok, lines
    if stat and stat.type == 'file' and stat.size < 4 * 1024 * 1024 then
      ok, lines = pcall(vim.fn.readfile, path, '', bounds[item.bufnr] + 16)
    end
    file = ok and lines or false
    files[item.bufnr] = file
  end
  local line = file and file[item.lnum]
  if not line then return 'unverified_location' end
  if not snippet then return 'unverified_location' end
  if snippet ~= line then
    local column = 0
    local expanded = line:gsub('([^\t]*)\t', function(before)
      column = column + vim.fn.strdisplaywidth(before)
      local width = tabstop - column % tabstop
      column = column + width
      return before .. (' '):rep(width)
    end)
    if snippet ~= expanded then return 'unverified_location' end
  end

  local first = item.lnum
  while first > 1 and continuation(file[first - 1]) do first = first - 1 end
  local parts = {}
  for i = first, #file do
    local fragment = continuation(file[i])
    parts[#parts + 1] = fragment or file[i]
    if not fragment then break end
    if i == #file then return 'unverified_location' end
  end
  local logical = table.concat(parts):gsub('^\239\187\191', ''):gsub('/%*.-%*/', ' ')
    :gsub('^%s*%%:', '#'):gsub('^%s*%?%?=', '#')
  local directive = logical:match('^%s*#%s*([%a_]+)')
  -- A block comment can start on the preceding physical line and close
  -- immediately before a diagnostic directive's name.
  if directive == 'error' or directive == 'warning' or directive == 'pragma'
    or line:sub(1, item.col):find('*/', 1, true) then return 'project_text' end
end

local function inspect_items(items, evidence)
  local result, files, previous, parent = {}, {}, nil, nil
  local include_stack, bounds = {}, {}
  for _, item in ipairs(items) do
    if item.bufnr ~= 0 and item.lnum > 0 then
      bounds[item.bufnr] = math.max(bounds[item.bufnr] or 0, item.lnum)
    end
  end
  for index, item in ipairs(items) do
    local text = item.text
    local body, code = split(vim.trim(text), evidence.domain)
    local message, level, prefix = classify(body, levels[item.type:lower()])
    if not level and item.lnum == 0 then
      local tool, tail = body:match('^([^:]+): (.+)$')
      if tool == evidence.identity.executable then
        message, level, prefix = classify(tail)
        prefix = tool .. ': ' .. prefix
      end
    end
    local interface = item.lnum == 0 and 'driver' or 'quickfix'
    local record = { raw_text = text, code = code, level = level, text = text,
      tool = evidence.domain, version = evidence.identity.version, reason = 'unclassified_output' }
    result[index] = record
    if evidence.domain == 'clang' and evidence.source_locations and loose_item(item)
      and (text:match('^In file included from .+:[1-9]%d*:$') or text == 'In included file:') then
      include_stack[#include_stack + 1] = record
    elseif interface == 'driver' and not level then
      include_stack = {}
      local origin = (item.bufnr ~= 0 and vim.fs.basename(vim.api.nvim_buf_get_name(item.bufnr)))
        or body:match('^([^:]+):')
      origin = origin and vim.fs.basename(origin)
      if origin and (origin == 'ld' or origin:match('^ld[%.%-]') or origin == 'lld' or origin == 'as') then
        record.tool, record.version, record.reason = origin, nil, 'subtool_output'
      end
    elseif item.valid == 1 or interface == 'driver' then
      local driver = interface == 'driver' and evidence.domain == 'clang'
        and (prefix:find(evidence.identity.executable .. ': ', 1, true) == 1
          or (item.bufnr ~= 0 and vim.fs.basename(vim.api.nvim_buf_get_name(item.bufnr)) == evidence.identity.executable)
          or (evidence.frontend_only and loose_item(item) and prefix ~= ''))
      if level ~= 'note' then previous, parent = code, record end
      if evidence.domain == 'clang-tidy' and level == 'note' and not code then
        code = previous
        record.code = code
      end
      if level == 'note' and parent and message:find("from 'diagnose_if' attribute", 1, true) then
        parent.reason, parent.text = 'project_text', parent.raw_text
      end
      local warning = code and (code:match(',(%-W[^,]+)$') or code)
      local location_reason
      if interface ~= 'driver' then
        local snippet = source_line(items, index, item.lnum)
        if evidence.domain == 'clang-tidy' and level == 'note' and code == nil then
          location_reason = 'unverified_location'
        else
          location_reason = source_guard(item, files, bounds, snippet, evidence.tabstop)
        end
      end
      if warning and free_codes[warning] then
        record.reason = 'project_text'
      elseif location_reason then
        record.reason = location_reason
      elseif driver or (interface ~= 'driver' and evidence.source_locations) then
        local translated, reason, context, id, nested =
          match_message(evidence.domain, message, code, level, interface)
        record.reason, record.context, record.entry_id, record.nested_entry_id = reason, context, id, nested
        if reason == 'translated' then
          record.text = prefix .. translated .. (record.code and body ~= vim.trim(text) and (' [' .. record.code .. ']') or '')
        end
      end
      if interface ~= 'driver' and not location_reason and evidence.source_locations then
        for _, preamble in ipairs(include_stack) do
          preamble.text, preamble.reason, preamble.context, preamble.entry_id =
            match_message('clang', preamble.raw_text, nil, nil, 'include_stack')
        end
      end
      include_stack = {}
    end
  end
  return result
end

local function capture(event)
  local win = vim.api.nvim_get_current_win()
  pending[win] = {
    method = event.match, cwd = vim.uv.cwd(), path = vim.env.PATH, override = vim.env.CCC_OVERRIDE_OPTIONS,
    bufnr = vim.api.nvim_get_current_buf(),
    compiler = vim.b.current_compiler,
    list_id = lists.get(event.match == 'lmake' and lists.owner(win) or nil, { id = 0 }).id,
  }
end

local function act(event, build)
  local loc = event.match == 'lmake'
  if not config.enabled or not (loc and config.loclist or not loc and config.quickfix) then return end
  local origin = vim.api.nvim_get_current_win()
  local win = loc and lists.owner(origin) or nil
  local list = lists.get(win, { id = 0, title = 1, quickfixtextfunc = 1, changedtick = 1 })
  if not build or build.method ~= event.match or list.id == build.list_id then return end
  local command = vim.trim((list.title or ''):sub(2))
  local domain, executable, name, args = direct_command(command)
  local wf_tool = not domain and workflow_tool(command, build.compiler) or nil
  local observation = { list = loc and 'loclist' or 'quickfix', tool = domain or wf_tool, reason = 'unknown_source' }
  local record = { cwd = build.cwd, id = list.id, observation = observation }
  builds[origin] = record
  if wf_tool then
    if not require('nvim-zh.adapters.evidence').verified_neovim({ ['0.12.6'] = true, ['0.13.0'] = true }) then
      observation.reason = 'unverified_interface'; return
    end
    if not lists.available(win, list, 'compiler') then observation.reason = 'external_override'; return end
    list.items = lists.get(win, { id = list.id, items = 1 }).items
    local records = lists.install(win, list, 'compiler', function(items)
      return inspect_workflow_items(items, wf_tool)
    end, function()
      if not config.enabled or not (loc and config.loclist or not loc and config.quickfix) then return end
      return catalog.revision('nvim-ui')
    end)
    if not records then observation.reason = 'projection_failed'; return end
    local counts = {}
    for _, row in ipairs(records) do counts[row.reason] = (counts[row.reason] or 0) + 1 end
    observation.reason, observation.results = 'verified', counts
    require('nvim-zh.runtime').changed('adapters')
    return
  end
  if not domain then return end
  if build.cwd ~= vim.uv.cwd() or build.path ~= vim.env.PATH or build.override ~= vim.env.CCC_OVERRIDE_OPTIONS
    or build.bufnr ~= vim.api.nvim_get_current_buf() then observation.reason = 'unverified_context'; return end
  if not require('nvim-zh.adapters.evidence').verified_neovim({ ['0.12.6'] = true, ['0.13.0'] = true }) then
    observation.reason = 'unverified_interface'; return
  end
  if not lists.available(win, list, 'compiler') then observation.reason = 'external_override'; return end
  if not packs.has_tool(domain) then observation.reason = packs.tool_reason(domain); return end
  -- These options can change diagnostic ownership, location or output schema.
  -- Keep the display unmodified for those invocations.
  local source_locations, frontend_only = domain == 'clang-tidy', false
  local tabstop = 8
  if domain == 'clang' and build.override then
    observation.reason = 'unverified_interface'
    return
  end
  for _, arg in ipairs(args) do
    if arg:match('^[@]') or arg:match('^%-X') or arg:match('^%-fplugin')
      or arg:match('^%-%-config') or arg:match('^%-fdiagnostics%-format')
      or arg:match('^%-fno%-diagnostics%-show%-option') or arg:match('^%-%-load')
      or arg:match('^%-%-experimental%-custom%-checks') or arg:match('^%-%-extra%-arg')
      or arg == '-fno-caret-diagnostics' or arg == '-fno-integrated-as' or arg:match('^%-B') then
      observation.reason = 'unverified_interface'
      return
    end
    frontend_only = frontend_only or arg == '-fsyntax-only' or arg == '-E'
    source_locations = source_locations or frontend_only or arg == '-c' or arg == '-S'
    local requested_tabstop = domain == 'clang' and tonumber(arg:match('^%-ftabstop=(%d+)$'))
    if requested_tabstop and requested_tabstop >= 1 and requested_tabstop <= 100 then tabstop = requested_tabstop end
  end
  observation.reason = 'probing'
  local path, key = tool_path(executable)
  local token = generation
  packs.ensure_tool(domain, true)
  local function apply_identity(identity)
    if token ~= generation or builds[origin] ~= record or not config.enabled
      or not (loc and config.loclist or not loc and config.quickfix)
      or (win and not vim.api.nvim_win_is_valid(win)) then return end
    local current = lists.get(win, { id = list.id, changedtick = 1, quickfixtextfunc = 1 })
    if current.id ~= list.id or current.changedtick ~= list.changedtick or not lists.available(win, current, 'compiler') then
      observation.reason = 'stale_list'
      return
    end
    if key and fingerprint(path) ~= key then observation.reason = 'stale_tool'; return end
    if not packs.ensure_tool(domain, true, function() apply_identity(identity) end) then return end
    local reason = packs.tool_reason(domain, identity, 'quickfix')
    observation.version, observation.reason = identity and identity.version, reason
    if reason == 'verified' then
      if not source_locations then observation.reason = 'driver_only' end
      list.items = lists.get(win, { id = list.id, items = 1 }).items
      local evidence = { domain = domain, identity = identity, source_locations = source_locations,
        frontend_only = frontend_only, tabstop = tabstop }
      local records = lists.install(win, list, 'compiler', function(items) return inspect_items(items, evidence) end, function()
        if not config.enabled or not (loc and config.loclist or not loc and config.quickfix)
          or packs.tool_reason(domain, identity, 'quickfix') ~= 'verified' then return end
        if fingerprint(identity.path) == identity.key then return catalog.revision(domain) end
      end)
      if not records then observation.reason = 'projection_failed'; return end
      local counts = {}
      for _, row in ipairs(records) do counts[row.reason] = (counts[row.reason] or 0) + 1 end
      observation.results = counts
    end
    require('nvim-zh.runtime').changed('adapters')
  end
  probe(path, key, name, function(identity)
    local ok, err = pcall(apply_identity, identity)
    if not ok and builds[origin] == record then
      observation.reason, observation.error = 'projection_failed', tostring(err)
    end
  end)
end

function M.setup(opts)
  config = vim.deepcopy(opts)
  if config.enabled then
    lists.refresh('compiler')
    if not group then
      group = vim.api.nvim_create_augroup('NvimZhCompiler', { clear = true })
      vim.api.nvim_create_autocmd('QuickFixCmdPre', { group = group, pattern = { 'make', 'lmake' }, callback = capture })
      vim.api.nvim_create_autocmd('QuickFixCmdPost', { group = group, pattern = { 'make', 'lmake' },
        callback = function(event)
          local win = vim.api.nvim_get_current_win()
          local build = pending[win]
          pending[win] = nil
          local ok, err = pcall(act, event, build)
          if not ok and build then
            builds[win] = { cwd = build.cwd, observation = { reason = 'projection_failed', error = tostring(err) } }
          end
        end })
      vim.api.nvim_create_autocmd('WinClosed', { group = group,
        callback = function(event)
          local win = tonumber(event.match)
          if win then builds[win], pending[win] = nil, nil end
        end })
    end
  else
    generation = generation + 1
    builds, pending = {}, {}
    if group then vim.api.nvim_del_augroup_by_id(group); group = nil end
    lists.clear('compiler')
  end
end

function M.teardown()
  generation = generation + 1
  config = {}
  if group then vim.api.nvim_del_augroup_by_id(group); group = nil end
  builds, pending, probes = {}, {}, {}
  lists.clear('compiler')
end

M.raw = lists.raw

function M.raw_text()
  local row = M.raw()
  if not row then return '没有可读取的 quickfix 或 location list 条目' end
  local fields = { '原文：' .. row.raw_text }
  if row.code then fields[#fields + 1] = '代码：' .. row.code end
  if row.tool then fields[#fields + 1] = '来源：' .. row.tool .. ' ' .. (row.version or '') end
  return table.concat(fields, ' · ')
end

function M.quickfix_formatter(tool)
  if type(tool) ~= 'string' or not vim.tbl_contains({ 'ctest', 'cmake', 'sanitizer', 'gcc' }, tool) then
    return nil
  end
  if vim.o.quickfixtextfunc ~= '' then return nil end
  return function(info)
    if vim.o.quickfixtextfunc ~= '' or not config.enabled then return {} end
    local win = info.quickfix == 0 and lists.owner(info.winid) or nil
    local items = lists.get(win, { id = info.id, items = 1 }).items or {}
    local out = {}
    for i = info.start_idx, info.end_idx do
      local item = items[i]
      local projected = item and project_workflow_text(tool, item.text) or nil
      if projected and projected ~= item.text then
        local name = item.module ~= '' and item.module or (item.bufnr ~= 0 and vim.fn.bufname(item.bufnr) or '')
        local loc = item.lnum > 0 and tostring(item.lnum) or ''
        if item.col > 0 then loc = loc .. ' col ' .. item.col end
        out[#out + 1] = name .. '|' .. loc .. '| ' .. projected:gsub('\n', ' ')
      else
        out[#out + 1] = ''
      end
    end
    return out
  end
end

function M.info(win)
  win = win or vim.api.nvim_get_current_win()
  local owner = lists.owner(win)
  local record = builds[win] or builds[owner]
  local scope = record and window_cwd(owner)
  return { enabled = config.enabled == true, quickfix = config.quickfix == true,
    loclist = config.loclist == true, last = record and record.cwd == scope and vim.deepcopy(record.observation) or nil }
end

return M
