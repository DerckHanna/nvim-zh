local compiler = require('nvim-zh.compiler')

local function check(condition, message)
  if not condition then error(message, 2) end
end

local orig_qftf = vim.o.quickfixtextfunc
local orig_makeprg = vim.o.makeprg

require('nvim-zh').setup({
  modules = {
    core = { enabled = false },
    help = { enabled = false },
    ui = { notify = false, prompts = false, echo = false },
    plugins = { auto = false },
    diagnostics = { enabled = false },
    lsp = { messages = false, progress = false, hints = false },
    compiler = { enabled = true, quickfix = true, loclist = true },
  },
})

-- 1. Unknown tool returns nil; supported tools return formatters.
check(compiler.quickfix_formatter('unknown-tool') == nil, 'unknown tool must return nil')
local fmt_ctest = compiler.quickfix_formatter('ctest')
local fmt_cmake = compiler.quickfix_formatter('cmake')
local fmt_san = compiler.quickfix_formatter('sanitizer')
local fmt_gcc = compiler.quickfix_formatter('gcc')
check(type(fmt_ctest) == 'function', 'ctest formatter must be a function')
check(type(fmt_cmake) == 'function', 'cmake formatter must be a function')
check(type(fmt_san) == 'function', 'sanitizer formatter must be a function')
check(type(fmt_gcc) == 'function', 'gcc formatter must be a function')

-- 2. Formatter projects Chinese summaries while preserving raw getqflist() verbatim.
local raw_items = {
  { text = 'No tests were found!!!' },
  { text = 'The following tests FAILED:' },
  { text = '      1/2 Test #1: pool_smoke .......................   Passed    0.01 sec' },
  { text = 'user custom log line with no template' },
}
vim.fn.setqflist({}, ' ', { title = 'ctest', items = raw_items })
local qf_id = vim.fn.getqflist({ id = 0 }).id
local lines = fmt_ctest({ quickfix = 1, winid = 0, id = qf_id, start_idx = 1, end_idx = #raw_items })
check(#lines == #raw_items, 'ctest formatter must return one entry per requested item')
check(lines[1]:find('未找到任何测试', 1, true) ~= nil, 'ctest empty line should project to Chinese')
check(lines[2]:find('以下测试失败', 1, true) ~= nil, 'ctest failed header should project to Chinese')
check(lines[3]:find('通过', 1, true) ~= nil and lines[3]:find('pool_smoke', 1, true) ~= nil,
  'ctest passed row should translate status while preserving test name')
check(lines[4] == '', 'unclassified user text must fall back to empty string (default raw display)')

local after_raw = vim.fn.getqflist()
check(#after_raw == #raw_items, 'getqflist count must remain unchanged')
for idx, item in ipairs(raw_items) do
  check(after_raw[idx].text == item.text, 'getqflist item ' .. idx .. ' raw text must remain verbatim')
end

-- Sanitizer formatter handles both raw UBSan lines and errorformat-stripped UBSan lines, plus ASan/TSan.
local san_items = {
  { text = '==123==ERROR: AddressSanitizer: heap-buffer-overflow on address 0x10' },
  { text = 'runtime error: signed integer overflow: 2147483647 + 1' },
  { text = 'signed integer overflow: 2147483647 + 1 cannot be represented in type \'int\'' },
  { text = 'WARNING: ThreadSanitizer: data race (pid=42)' },
  { text = 'unrelated program output' },
}
vim.fn.setqflist({}, ' ', { title = 'sanitizer', items = san_items })
local san_id = vim.fn.getqflist({ id = 0 }).id
local san_lines = fmt_san({ quickfix = 1, winid = 0, id = san_id, start_idx = 1, end_idx = #san_items })
check(san_lines[1]:find('堆缓冲区溢出', 1, true) ~= nil, 'ASan category must project to Chinese')
check(san_lines[2]:find('有符号整数溢出', 1, true) ~= nil, 'UBSan full line must project to Chinese')
check(san_lines[3]:find('有符号整数溢出', 1, true) ~= nil, 'UBSan errorformat-stripped line must project to Chinese')
check(san_lines[4]:find('数据竞争', 1, true) ~= nil, 'TSan category must project to Chinese')
check(san_lines[5] == '', 'unrelated sanitizer output must stay unmodified')

-- CMake and GCC formatters.
vim.fn.setqflist({}, ' ', { title = 'cmake', items = {
  { text = 'Configuring incomplete, errors occurred!' },
  { text = '-- Configuring incomplete, errors occurred!' },
} })
local cm_id = vim.fn.getqflist({ id = 0 }).id
local cm_lines = fmt_cmake({ quickfix = 1, winid = 0, id = cm_id, start_idx = 1, end_idx = 2 })
check(cm_lines[1]:find('配置未完成', 1, true) ~= nil, 'cmake failure summary must project to Chinese')
check(cm_lines[2]:find('-- 配置未完成', 1, true) ~= nil, 'cmake dashed failure summary must project to Chinese')

vim.fn.setqflist({}, ' ', { title = 'gcc', items = { { text = "error: 'unknown_symbol' was not declared in this scope" } } })
local gcc_id = vim.fn.getqflist({ id = 0 }).id
local gcc_lines = fmt_gcc({ quickfix = 1, winid = 0, id = gcc_id, start_idx = 1, end_idx = 1 })
check(gcc_lines[1]:find('错误：', 1, true) ~= nil and gcc_lines[1]:find("'unknown_symbol'", 1, true) ~= nil,
  'gcc error prefix must project while protecting identifier')

-- 3. External quickfixtextfunc coexistence: never overwrite and always yield.
vim.o.quickfixtextfunc = 'v:lua.my_external_qftf'
check(compiler.quickfix_formatter('ctest') == nil,
  'quickfix_formatter must return nil when external quickfixtextfunc is set')
local yielded = fmt_ctest({ quickfix = 1, winid = 0, id = qf_id, start_idx = 1, end_idx = 1 })
check(#yielded == 0, 'existing formatter closure must yield {} when external quickfixtextfunc is set')

-- Trigger QuickFixCmdPre/Post with external quickfixtextfunc set -> must record external_override.
vim.b.current_compiler = 'nvim-zh-ctest'
vim.api.nvim_exec_autocmds('QuickFixCmdPre', { pattern = 'make' })
vim.fn.setqflist({}, ' ', { title = ':ctest --test-dir build', items = { { text = 'No tests were found!!!' } } })
vim.api.nvim_exec_autocmds('QuickFixCmdPost', { pattern = 'make' })
check(vim.o.quickfixtextfunc == 'v:lua.my_external_qftf', 'external quickfixtextfunc option must not be overwritten')
local ext_qf = vim.fn.getqflist({ quickfixtextfunc = 1 })
check(ext_qf.quickfixtextfunc == '', 'list-local quickfixtextfunc must not be installed under external override')
local ext_info = compiler.info()
check(ext_info.last and ext_info.last.reason == 'external_override',
  'compiler.info() must record external_override when global quickfixtextfunc is owned externally')

-- 4. Clear external quickfixtextfunc, install projection via QuickFixCmdPost, then verify disable/teardown restoration.
vim.o.quickfixtextfunc = ''
vim.api.nvim_exec_autocmds('QuickFixCmdPre', { pattern = 'make' })
vim.fn.setqflist({}, ' ', { title = ':ctest --test-dir build', items = { { text = 'No tests were found!!!' } } })
vim.api.nvim_exec_autocmds('QuickFixCmdPost', { pattern = 'make' })
local owned_qf = vim.fn.getqflist({ id = 0, quickfixtextfunc = 1, items = 1 })
check(type(owned_qf.quickfixtextfunc) == 'function', 'compiler should install list-local quickfixtextfunc')
check(owned_qf.items[1].text == 'No tests were found!!!', 'raw quickfix item text must stay verbatim after install')
local owned_info = compiler.info()
check(owned_info.last and owned_info.last.reason == 'verified', 'compiler.info() should report verified')

-- Disabling compiler must clear owned list-local quickfixtextfunc and silence formatter closures.
compiler.setup({ enabled = false, quickfix = true, loclist = true })
local cleared_qf = vim.fn.getqflist({ id = owned_qf.id, quickfixtextfunc = 1 })
check(cleared_qf.quickfixtextfunc == '', 'disabling compiler must restore list quickfixtextfunc to empty')
local disabled_out = fmt_ctest({ quickfix = 1, winid = 0, id = owned_qf.id, start_idx = 1, end_idx = 1 })
check(#disabled_out == 0, 'formatter closure must return {} when compiler is disabled')

-- Re-enable, install again, then verify teardown restores cleanly.
compiler.setup({ enabled = true, quickfix = true, loclist = true })
vim.api.nvim_exec_autocmds('QuickFixCmdPre', { pattern = 'make' })
vim.fn.setqflist({}, ' ', { title = ':ctest --test-dir build', items = { { text = 'No tests were found!!!' } } })
vim.api.nvim_exec_autocmds('QuickFixCmdPost', { pattern = 'make' })
local owned2 = vim.fn.getqflist({ id = 0, quickfixtextfunc = 1 })
check(type(owned2.quickfixtextfunc) == 'function', 're-enabled compiler should install quickfixtextfunc again')

compiler.teardown()
local after_td = vim.fn.getqflist({ id = owned2.id, quickfixtextfunc = 1 })
check(after_td.quickfixtextfunc == '', 'teardown must restore list quickfixtextfunc to empty')
check(compiler.info().enabled == false, 'teardown must leave compiler disabled')

vim.o.quickfixtextfunc = orig_qftf
vim.o.makeprg = orig_makeprg
print('COMPILER_BUILD_WORKFLOW_SPEC=PASS')
