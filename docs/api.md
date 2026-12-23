# Lua API

公共入口只有 `require('nvim-zh')` 暴露的函数。其他 `nvim-zh.*` 模块属于内部实现，不作为稳定插件接口。

普通查询不会隐式执行 setup、联网、安装、更新、生成 locale 或写入资源缓存。返回的配置和状态快照是副本，修改它不会改变插件状态。

## `setup(opts?)`

```lua
local zh = require('nvim-zh').setup()
```

校验并应用配置，返回主模块。重复调用以新的基础配置和本地 JSON 准备候选。校验、原生应用和资源发布成功后才更新有效配置。配置项见[配置文档](configuration.md)。

原生模块准备私有 locale 时会异步完成。同步仍在进行时，新的配置会进入同一队列。需要等待队列完成时，可使用 `refresh(callback)` 的完成回调。

实现代码更新不会通过 setup 强制热执行；需要重启时，`status().runtime.restart_required` 为 `true`。

## `status()`

```lua
local snapshot = require('nvim-zh').status()
```

返回结构化只读快照，主要字段如下：

| 字段 | 内容 |
|---|---|
| `configured` | 是否已成功应用 setup 配置 |
| `config` | 当前有效配置的深拷贝 |
| `version` | 运行版本、磁盘安装版本、实现标识、活动/安装资源集和资源摘要 |
| `runtime` | 同步状态、错误、代次、待重启状态和本地配置文件状态 |
| `native` | gettext 绑定、消息语言、MO 路径、平台降级原因 |
| `help` | 中文 Help 路径、索引与 `'helplang'` 状态 |
| `ui` | notify、input/select、select_items、echo 的启用/活动/原因 |
| `adapters` | 第三方适配器的固定验证组合、安装观察和各显示面的状态与证据 |
| `packs` | 包登记、选定与活动版本及 SHA-256、待验证或待重启状态、任务阶段和最近错误 |
| `diagnostics` | 各诊断显示接缝与本进程实际观察 |
| `compiler` | 编译器列表显示开关、来源窗口及其工作目录中的最后一次构建观察 |
| `lsp` | clangd 显示接缝和当前 Buffer 优先的客户端状态，包含各协议方法的兼容原因 |
| `nvim_version` / `v_lang` / `helplang` | 当前 Neovim 与语言状态 |

`version.running_implementation` 与 `version.installed_implementation` 不同，表示磁盘实现已变化；不能据此认为当前进程已经执行新代码。

常见状态原因包括 `disabled`、`not_loaded`、`unsupported_api`、`external_override`、`degraded`、`unsupported` 和 `restore_failed`。未检查与不通过是不同状态。

## `translate(spec)`

```lua
local text, status, entry_id = require('nvim-zh').translate({
  domain = 'my-plugin',
  context = 'menu', -- 可省略，默认 ''
  msgid = 'File {name}',
  args = { name = 'demo.lua' },
})
```

输入字段：

- `domain`：必填目录名。
- `context`：可选字符串，用于区分多义词和使用场景。
- `msgid`：必填原始英文文本。
- `args`：命名模板使用 Table；printf 模板使用保持原顺序和类型的数组。
- `formatted = true`：`msgid` 已包含动态值时，仅匹配目录中锚定且转义的受控模板。
- `translated = true`：调用方明确声明文本已经翻译，跳过再次翻译。
- `observe = false`：内部差分适配使用，不把一次上下文试探记为独立用户观察。

返回 `text, status, entry_id`；`status` 为 `translated` 或 `fallback`。显式查询同步准备已登记的对应词库。未知文本、歧义、非法参数、目录错误和规则异常均回退原始 `msgid`，不做模糊猜测。

## `register_catalog(domain, loader, metadata?)`

```lua
require('nvim-zh').register_catalog('my-plugin', function()
  return {
    schema = 1,
    domain = 'my-plugin',
    locale = 'zh_CN',
    entries = {
      { context = '', msgid = 'Save', msgstr = '保存' },
    },
  }
end, { source = 'my-plugin/l10n' })
```

注册懒加载目录，成功返回 `true`。domain 必须合法且不能重复注册，loader 必须是函数，metadata 必须是 Table。loader 返回的目录会经过 schema、domain、locale、空译文和重复键校验；用户覆盖在内置条目之后合并。

`refresh()` 会使已注册目录在下次使用时重新加载。外部 loader 自己的依赖缓存仍由调用方管理，插件不会清空整个 `package.loaded`。

## `register_adapter_source(id, directory)`

使用镜像或其他管理器时，在目标插件加载前登记源码根目录。标准 `vim.pack` 安装按清单仓库地址自动识别。仅加载清单指定的模块时记录实际执行的源码摘要和模块代次。版本相关接缝按匹配结果激活。插件管理器的加载回调用法见[第三方插件适配](adapters.md#启用版本相关接缝)。

## `register_adapter(definition)`

从可信 Lua 配置显式注册外置包提供的适配器。定义使用 `api = 1`，并提供唯一的 `id`、`domain`、已验证的 `catalog` 及 `surfaces`。每个显示面声明 `module`、只读的 `probe(module)` 和 `mount(scope, target)`。`probe` 返回可挂载的目标，或者等待原因。`mount` 可以使用 `scope.translate(context, text)`、`scope.wrap(object, key, factory)`、`scope.autocmd(event, options)` 与 `scope.defer(release)`。可将 `scope.wrap` 返回的所有权查询函数作为 `mount` 的返回值。插件接管同一函数时，适配器保留外部替换。

注册返回幂等的释放函数，移除当前适配器和其目录。`modules.plugins.disabled` 可按 ID 禁用外置适配。示例见[外置适配配置](adapter-system-design.md#第三方-help-与外置适配包)。

## `raw()` 和 `raw_text()`

`raw()` 返回当前 quickfix 或 location list 条目的副本。诊断及编译器列表的中文译文在渲染时生成，列表查询与跳转沿用上游条目。可取得时包含原文本 `raw_text`、工具代码 `code`、来源 `tool` 与匹配原因 `reason`，以及原条目 `item`。无条目时返回 `nil`。`raw_text()` 返回供 `:NvimZhRaw` 使用的文本。当前光标所在行的 LSP 原文可用 `:NvimZhDiagnosticRaw` 或 `vim.diagnostic.get()` 查看。

## `format_diagnostic(diagnostic)`

面向自定义诊断渲染器（如用户自定义 `virtual_text.format`、Trouble 或 Snacks 格式化函数）的可组合只读显示函数。仅在 `modules.diagnostics.enabled` 为真且来源与版本均已验证时返回中文显示文本；不修改传入的 `vim.Diagnostic` 表，其余情况原样返回 `diagnostic.message`。

## `quickfix_formatter(tool)`

面向自定义 `vim.fn.setqflist()` 工作流的可组合只读 `quickfixtextfunc` 构造器，支持 `'ctest'`、`'cmake'`、`'sanitizer'` 与 `'gcc'`。仅对固定工具摘要与分类文案进行中文显示投影，保留 `getqflist()` 原始条目、测试名、地址与跳转位置；当全局 `&quickfixtextfunc` 已被外部占用时返回 `nil`。

## `stats()`

```lua
local stats = require('nvim-zh').stats()
```

返回：

- `static.domains`：当前已加载目录及其条目数；未加载目录不会为了统计而被强制加载。
- `runtime`：当前进程中，通过已接入入口观察到的 `observed/translated/fallback`、去重记录和淘汰状态。
- `missing`：缺失记录条数、回退次数、容量和开关。

这些数字不是全 Neovim、整个第三方插件或整个语言服务器的汉化率。固定 fixture 的命中统计只属于相应测试，不进入运行时覆盖率。

## `missing()`

```lua
local rows = require('nvim-zh').missing()
```

返回按出现次数排序的脱敏记录。每行包含 `domain/context/key/msgid/count/dynamic`；动态文本、路径和超长原文使用摘要标签。记录只保存在当前进程。

## `open()`

```lua
local win, err = require('nvim-zh').open()
```

打开或聚焦中文面板，成功返回 Window id。没有 UI 时返回 `nil, err`。打开面板读取本地状态，汉化包操作从「汉化包」页显式触发。面板操作见 `:help nvim-zh-packs`。

## `check(callback?)`

```lua
local id = require('nvim-zh').check(function(result)
  if result.status == 'ok' then
    vim.print(result.results)
  end
end)
```

启动只读健康检查并返回任务 id。回调字段包括：

- `ok`：检查流程是否成功完成；单项警告仍属于成功完成的检查。
- `status`：`ok`、`degraded`、`error` 或 `cancelled`。
- `task_id`：与返回值对应的任务 id。
- `results`：成功时的结构化检查项，各项含 `name/status/message`。
- `error_code` / `error`：失败或取消原因；取消可为 `superseded` 或 `stopped`。

再次调用会使尚未完成的旧检查明确取消，最新结果写入检查快照。`:NvimZhCheck` 和 `:checkhealth nvim-zh` 使用同一检查能力，但分别提供同步文字输出和 Neovim 标准健康界面。

## `refresh(callback?)`

```lua
local id = require('nvim-zh').refresh(function(result)
  vim.print(result.status, result.error)
end)
```

重新协调本地配置、已注册翻译目录和当前已安装资源，返回任务 id。**它不会联网、下载、修改 vim.pack 锁文件或选择另一个修订，也不是手动更新入口。**日常更新直接使用 `vim.pack.update()`，通常不需要调用此函数。

回调字段包括 `ok/status/error_code/error/restart_required/task_id`：

- `ok`：资源与配置成功应用，原生模块不受支持时可为 `degraded`。
- `degraded`：兼容资源已应用，但至少一个能力明确降级。
- `error`：候选或应用失败，已保留/恢复上一份有效状态。
- `cancelled`：teardown 或停止流程取消的任务。

并发请求合并到协调队列，回调按最后实际应用的状态完成。每个分配了任务 ID 的回调交付一次。清理旧代次后再交付取消回调，回调中可启动新的操作。

## `teardown()`

关闭面板，停止计时器、订阅和可取消任务，恢复仍由本插件拥有的 UI、诊断、LSP、第三方适配和原生进程状态。外部后来替换的函数、gettext 绑定或消息语言不会被抢回。

## LSP 数据

`vim.diagnostic.get()`、`LspProgress`、`client.progress`、用户注册的 fileStatus handler 和 `vim.lsp.buf_request_all()` 回调接收上游数据。选择器回调返回原动作，补全候选保留原协议对象。

`status().lsp.clangd_clients` 为当前缓冲区挂载的 clangd 客户端，`background_clangd_clients` 为其他仍连通的 clangd。每个客户端记录各方法的来源判定，`file_status` 仅显示当前缓冲区的状态。活跃进度按 token 列在 `progress_tokens`，`progress` 提供单条最近进度供面板显示。

## 状态变化事件

同步或适配状态变化后触发：

```lua
vim.api.nvim_create_autocmd('User', {
  pattern = 'NvimZhChanged',
  callback = function(event)
    -- event.data: schema, generation, reason
  end,
})
```

事件数据不包含原始配置或未脱敏文本。监听者不应在回调中无条件再次请求同步，以免形成事件循环。
