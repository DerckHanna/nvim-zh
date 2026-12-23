# 第三方插件适配

第三方适配的目标是改善常见交互，而不是追求插件数量。每个适配器只处理固定上游中能够证明来源和生命周期的显示文本；原始条目、回调参数、快捷键、路径、代码和用户数据仍由原插件拥有。

接入契约、上游更新机制与完整 TUI 门禁见[第三方插件中文适配系统设计](adapter-system-design.md)。

## 通用行为

- 在 `:NvimZh` 的「汉化包」页安装所需汉化包。目标插件及其依赖由用户原有的插件管理器安装。
- 默认只检查 `package.loaded` 中已经加载的模块，不为了汉化强制加载插件。
- `modules.plugins.auto = false` 关闭全部第三方适配；`disabled` 按名称关闭单个适配器。
- `lazy_load = true` 时使用 `User LazyLoad`，并在后续 Buffer/焦点边界补检已加载模块。
- 重复 setup 不叠加 wrapper。模块表被整体替换时按新代际重新接入；同一模块的函数被外部替换时报告 `external_override`，不抢回。
- 翻译目录更新用于后续自然调用。已经显示的边框、帮助 Buffer 或已创建 keymap 不会被强制重写。
- 使用通知标题路由的接缝通过精确 `opts.title` 和上游通知入口的来源匹配 domain。固定插件前缀及空白原样保留，标题碰撞时保留用户的原文。
- `status().adapters` 按插件和接缝报告活动状态、运行时证据和降级原因。

固定 commit、源码 SHA-256 和测试组合位于 `manifests/adapters/`。正式接口可以在其他满足契约的修订上工作，版本相关接缝需要加载源码证据。

### 启用版本相关接缝

先调用 `require('nvim-zh').setup()`，再加载目标插件。使用 `vim.pack` 且 `src` 与清单仓库地址一致时，适配器会识别实际加载目录，即使包名经过重命名。

```lua
require('nvim-zh').setup()
vim.pack.add({
  { src = 'https://github.com/nvim-lua/plenary.nvim' },
  { src = 'https://github.com/nvim-telescope/telescope.nvim',
    version = '1e1bab730218eaf97fce743be3f56e51075928ac' },
})
```

使用其他管理器或镜像时，在首次加载目标模块前调用
`require('nvim-zh').register_adapter_source('telescope', plugin_dir)`。若启用 `vim.loader`，应在设置 nvim-zh 前启用缓存加载器。

缺少加载证据或实际源码已经变化时，相关显示面使用上游文案。上游包更新后，可从 `:checkhealth nvim-zh` 查看哪些接缝需要重新加载，以及哪些接缝仍然可用。

## which-key

固定上游：`3aab2147e74890957785941f0c1ad87d0a44c15a`。

### 已接入

- 内置 operators、motions、text objects、windows、z、nav、g presets 的固定描述。
- marks/registers 的组名和固定含义，以及拼写建议入口。
- 自动生成的 keymap 数量、弹窗底部的关闭/返回/滚动、健康检查和常用中文帮助主题。
- 通过精确 `which-key.nvim` 通知标题路由的固定通知，保留 level、once、title 和 Markdown 通知行为。

原始 mapping、lhs/rhs/mode、buffer 和执行回调不被替换。用户 spec、寄存器内容、mark 路径和拼写建议词不属于目录数据。

### 边界

`replace.desc` 是公开显示接缝，但只收到字符串，没有条目来源。精确 msgid 避免了模糊替换，却不能排除用户自定义描述恰好等于内置文本时也显示译文；原始用户 mapping 不会被修改。状态中的来源说明保留这个限制。

底部提示、marks/Register 标签和健康报告依赖固定加载证据。图标、来源数据、用户分组描述和其余上游帮助主题可能继续显示英文。

## Telescope

固定上游：`1e1bab730218eaf97fce743be3f56e51075928ac`。

### 已接入

- 内置 picker 的 prompt、results 和初始 preview 标题。
- 默认 `Prompt` / `Results`、模糊精炼后的标题、按键映射浮窗标题和常用中文帮助主题。
- Git 分支操作及编辑 Register 的固定提示、选中项操作消息和健康报告。
- `Previewer:title` 的静态和动态标题；动态路径等未知值自然回退。
- 通过精确 `telescope.nvim` 通知标题路由的固定通知，保留 `[telescope.<function>]: ` 前缀、level、once 和 title。

初始标题在固定版本的 `telescope.pickers.window.get_initial_window_options` **显示投影**中翻译，而不是改写 `picker.prompt_title`。因此 picker 内部仍保留英文行为值，`to_fuzzy_refine` 对 `Live Grep` 和 `LSP Dynamic Workspace Symbols` 的英文判断不被破坏。

这是有意的版本相关接缝：固定源码证明它只生成窗口标题，真实上游契约同时验证显示结果和内部行为值。它不是对所有 Telescope 版本的兼容性承诺。

### 边界

- entry/display/ordinal/value、finder、sorter、previewer 对象、quickfix 内容和用户查询保持不变。
- `actions.generate.refine` 在上游完成分支判断后翻译显示标题，查询词沿用原值。上游直接抛出的 Lua 错误和 `Untitled` 搜索结果字段沿用上游。
- 已打开的静态 border 不随目录更新强制刷新；动态 preview 在下一次自然标题查询时使用当前目录。
- 空结果行和数字进度没有需要翻译的固定文本，不修改用户自定义 `get_status_text`。

## nvim-tree

固定上游：`6e539e91302d2e201b078a45d214177140134523`。

### 已接入

- 默认 `on_attach` 的固定 mapping 描述，包括无参 setup 和 lazy.nvim 先执行插件 setup、后发送 `LazyLoad` 的顺序。
- 通过精确 `NvimTree` 通知标题路由的固定通知；无 title 支持时的 `[NvimTree]` 前缀原样保留。

默认描述保留精确 ASCII `nvim-tree: ` 前缀，只翻译后缀；这同时保留帮助页对前缀的解析。lhs/rhs/buffer、默认执行函数和回调不变。

### 边界

- 文件操作选择与确认、文件信息、Window 选择、帮助浮窗和过滤统计使用固定上游接缝。用户自定义 `on_attach` 描述沿用原文。
- 已有 Buffer 的 keymap 不会在目录更新或普通 explorer 刷新后自动重建；重新 attach/创建时才使用当前译文。
- 插件载入时登记的 12 条用户命令描述，以及 `:NvimTreeHiTest` 的开发者诊断表头沿用上游。
- prompt/select 的原始 items 和回调值保持原样。没有可靠来源信息时，不把 Yes/No、文件名或路径塞进全局目录猜测翻译。

## nvim-dap

固定上游：`cfa2d58f4537aca6ca83e2de1a0d9f1491121264`。

### 已接入

- 通过精确 `DAP` 通知标题路由的固定通知，保留错误、路径、配置名、会话/线程 ID 和退出码等动态载荷。
- `dap.ui.pick_one` / `pick_one_sync` 的固定 prompt，以及具有 `fn` / `action` / `pid` 结构证据的动作和进程 label。原始 item、选择索引、回调和 coroutine 行为不变。
- REPL 新建 Buffer 时的固定 mapping 描述，以及真实 `.help` / `help` / `.h` 执行范围内的 `Commands:`、`Custom commands:`；栈帧列表的固定跳转提示。`dap> `、命令 token、补全项和调试器输出不翻译。
- 设置变量、设置表达式和异常断点筛选器的直接 `vim.fn.input` 提示。投影只存在于对应公开动作/同步调用内，输入值、默认值和后续 session 请求保持原样。
- `breakpoints.to_qf_list` 的显示副本：根据原始断点字段重建固定前缀，不解析或改写最终用户文本。原始 quickfix 列表、Buf/行列和 `DAP Breakpoints` 内部标题不变。
- `health.check` 的固定健康报告文本，以及合成线程根节点的 `Threads` 标题；动态适配器名、路径和会话数据不变。

### 边界

- 已有 REPL Buffer 的 prompt callback 和历史行不会重建；适配器只接入后续自然创建/执行的接缝。
- 插件加载时登记的 `DapNew` / `DapEval` 命令描述沿用上游。launch.json 的 `Input` 回退提示与用户显式描述重名时无法区分；用户描述和选项也沿用原文。
- quickfix 同一 Buf/行存在多个断点且无法无歧义对应原始字段时回退原文，避免错配条件或日志消息。
- Widget 的固定空状态、异常诊断前缀及部分启动与解析错误有中文投影。调试器返回的正文、变量/帧/线程名称、日志和进程输出沿用来源文字。

## nvim-dap-ui

固定上游：`cc9dd33aade7f20bae414d0cba163bc60d4d4b43`。

### 已接入

- 通过精确 `nvim-dap-ui` 通知标题路由的固定通知，动态元素名、表达式和错误载荷保留原值。
- 固定版本 `Canvas.write` 显示投影，只处理 `DapUIBreakpointsInfo`、`DapUIWatchesEmpty`、`DapUISource` 三类高亮下的固定标签/占位文本。高亮位置按中文新字节宽度由原实现重新计算。
- Buffer 局部 mapping 的描述、浮窗默认元素标题、元素选择器的 prompt/label、值截断后的固定行数后缀，以及无活动会话等合成状态文本。
- 默认 `select_window` 路径的同步 `print("Select window: ")` 投影。自定义 `config.select_window` 不包装，原始 Window id 和按键选择逻辑不变。
- 无参 setup、重复 setup、晚加载和模块表换代；首次自然 render 即使用中文，不为了汉化强制加载插件。

共享 `nio.ui.select` 只有在 DAP UI 已完成 setup、候选项恰好是六个内置非 hover 元素 ID、且原 formatter 产生预期标签时才投影显示文本。原始 item、选择索引和回调结果不变；同 prompt 的其他选择器不命中。

### 边界

- 不扫描或重写已有 Buffer；目录更新后的文本在下一次自然 render 时生效。`DAP Scopes` 等 Buffer 名是查找身份，不作为标题翻译。
- 变量、作用域、表达式、栈帧、线程、路径、调试器输出和 DAP 协议数据保持原样。只有经过结构条件确认的固定合成文本进入目录。
- 依赖缺失、布局/注册错误等抛出值不属于显示投影，保持英文；图标本身和没有固定 hover 文案的 controls 不制造翻译。
- 默认 Window 选择的 print 包装是固定版本同步接缝，异常、重入和外部替换按所有权恢复；不接管全局消息 UI。

## nvim-dap-view

固定上游为 `e5a14a9dbbf8ffe53b590adcc097a8e7f3dd4d60`。

- 默认视图标签和按键描述随面板创建。例如只把变量视图的键改为 `L`，标签显示为「变量 [L]」。显式标题、动态标题函数、自定义视图和分区键使用 `dap-view.setup()` 提供的配置。
- 面板和悬浮求值的空状态、`g?`、输入与跳转选择、通知和配置错误在上游显示时翻译。DAP 错误正文、自定义格式、用户输入和回调收到的数据保留来源值。使用 Neovim 原有的通知去重键。
- 未配置边框时，中文 `g?` 浮窗使用单线边框显示标题。显式的 `help.border` 和 `'winborder'` 优先。
- CodeLLDB 的四个作用域、寄存器分组和 C++ 异常标签使用中文。作用域和异常选项以已启动的 `codelldb` 可执行文件及对应 DAP 字段确认来源。折叠状态、DAP 引用、过滤器 ID 和请求使用原始数据。其它适配器或无法确认来源的命令沿用原标签。
- `:help dap-view.txt` 和各主题标签提供与固定英文原文对应的全文翻译。
- 在首次 `require('dap-view')` 前启用 `nvim-zh` 或登记源码目录，让加载器记录源码证据。首次 `F5` 自动打开面板和手动 `:DapViewOpen` 共用显示入口。已有 Buffer、已创建映射和已打开浮窗在自然重建时采用新的语言设置。

## lazy.nvim 与 nvim-cmp

- lazy.nvim 提供 `User LazyLoad`，用于发现受支持插件。Lazy 主面板、安装进度、插件自有通知和 Help 沿用上游。
- nvim-cmp 汉化包以 `fe29aba4` 为上游组合，使用 SDK 2。`:CmpStatus` 的四组标题、三项配置弃用提示、自定义视图的默认类别和完整中文 Help 已纳入适配。
- 只有使用 nvim-cmp 默认 formatter 的自定义菜单才投影类别标签。用户 formatter 与 lspkind 持有自己的输出。原生菜单、候选名称、来源字段、筛选、编辑、snippet 和 resolve 使用上游值。
- 固定代码接缝在目标源码首次加载时取证。晚安装仍可使用已核对上游文档摘要的中文 Help。

## snacks.nvim

固定上游：`882c996cf28183f4d63640de0b4c02ec886d01f2`。

- 已接入：Dashboard 默认 preset 键位项描述与启动耗时页脚；Picker 自动生成的内置来源标题（仅限定在 `snacks/picker/core/picker.lua` 调用点，不影响 `source/gh.lua` 高亮组拼接）；`Snacks.picker.select` 与 `Snacks.input` 默认提示标题（并保持 `vim.ui.select == Snacks.picker.select` 与 `vim.ui.input == Snacks.input.input` 身份一致）；`Snacks.notifier` 历史标题、`Snacks.bufdelete` 确认框、`Snacks.notify` 固定提示以及 `:checkhealth snacks`。
- 边界：用户自定义的 Dashboard 条目、显式指定的 Picker/Input 标题、条目路径、终端输出和 lazygit 界面保持原文。

## blink.cmp

固定上游：`78336bc89ee5365633bcf754d93df01678b5c08f`（稳定发布标签 `v1.10.2`，覆盖 Neovim 0.12.6 与 0.13.0）。

- 已接入：`blink.cmp.lib.utils.notify` 分段通知消息（预编译二进制下载、源码构建、配置未知字段、构建日志状态等）、精确 `blink.cmp` 通知标题路由、补全菜单默认 `kind`（25 种 LSP 类别）与 `source_name`（5 个默认来源，保留用户自定义覆盖）以及 `:checkhealth blink.cmp` 报告。
- 边界：补全候选项、提供程序 ID、模块名、系统三元组及原始构建日志正文保持原文。

## cmake-tools.nvim

固定上游：`782a254c62a61af1d4febddd0d6dbc5ea414a027`（0.12.6 `baseline`）、`9b6b06f80d22c16080cc2efd06c63e9fe852e609`（0.13.0 `nvim_0_13`）。

- 已接入：精确 `CMakeTools` 通知标题路由及 `log.notify` / `notification.notify` 提示；构建类型、Target、预设、套件与快速开始向导的 `vim.ui.select` / `vim.ui.input` 交互标题；设置浮窗标题。
- 边界：CMake 构建输出、Target 名称、预设/套件名称和原始 CodeModel 数据保持原文。

## aerial.nvim

固定上游：`28fe6e822ae344544c379d60fcb13c9519a1f08a`（0.12.6 `baseline`）、`2f9fb98946b915c327e6d918508af53d59d9952a`（0.13.0 `nvim_0_13`）。

- 已接入：大纲窗口空状态（`No symbols`）、加载提示与后端不支持原因；`g?` 键位帮助浮窗与缓冲区默认映射描述；`:AerialInfo` 诊断输出及后端通知。
- 边界：符号名称、用户自定义动作描述和 Treesitter 原始查询解析错误保持原文。

## gitsigns.nvim

固定上游：`af9d944f1975414b5642cc189fb80af65f04d547`（覆盖 Neovim 0.12.6 与 0.13.0）。

- 已接入：精确 `gitsigns` 通知标题路由及 `message.{warn,error,error_once}`；Hunk 暂存、重置、撤销与导航的同步提示；`popup.{create,update}` 中的 Hunk 标题、Blame 提示与 Diff 帮助浮窗（仅翻译字符串高亮片段，不触碰差异代码正文）。
- 边界：差异正文、提交说明、作者名、SHA 和原始 git stderr 保持原文。

## conform.nvim

固定上游：`016802de402556da54c36bd7359b441266b01cdd`（0.12.6 `baseline`）、`d016443b1275c990cb7b278777e1129ee403191f`（0.13.0 `nvim_0_13`）。

- 已接入：`:ConformInfo` 信息窗口标题、状态与不可用原因（按中文字节宽度安全重算高亮范围）；`setup` / `resolve_formatters` / `format` 通知以及 `:checkhealth conform`。
- 边界：格式化器 stdout/stderr、原始日志文件正文和用户回调错误值保持原文。

## mini.nvim

固定上游：`b8a0af521530f8ee68c738657429eab59de6a2ae`（0.12.6 `baseline`）、`0ba9b9911720938f22d7c0bbdd6fd116888f6ddd`（0.13.0 `nvim_0_13`）。

- 已接入：优先覆盖当前启用子模块，包括 `mini.statusline` 长模式标签（保留单字母短模式）、`mini.surround` 交互输入提示与查找反馈，以及 `mini.ai` 边界输入与文本对象反馈。
- 边界：短模式缩写、文件名、图标字形及用户自定义状态栏内容函数保持原文。

## nvim-treesitter

固定上游：`37e52c733ada9d8d544d53a763140ef1ba404353`（0.12.6 `baseline`）、`adb5e8f64e96dd372bc77aab5fdab6bc7544fef0`（0.13.0 `nvim_0_13`）。

- 已接入：`nvim-treesitter.log.Logger.{info,warn,error}` 的解析器下载、生成、编译、安装、更新与卸载日志及报错（通过 `User TSUpdate` 生命周期钩子确保首次命令即时接管）；`:checkhealth nvim-treesitter` 健康报告。
- 边界：解析器查询定义、编译器 stdout/stderr 载荷、语言标识符和 ABI 版本号保持原文。

## noice.nvim

固定上游：`7bfd942445fb63089b59f97ca487d605e715f155`（覆盖 Neovim 0.12.6 与 0.13.0）。

- 已接入：`noice.source.notify` 通知桥接（保留 `vim.notify == noice.source.notify.notify` 身份供健康检查核验）、`noice.lsp.hover` 悬浮标题与 `noice.lsp.message` 显示接缝（保留 `vim.lsp.handlers['window/showMessage']` 归属），以及 `:checkhealth noice`。
- 边界：用户自定义通知正文、命令输出、LSP Markdown 文档正文与第三方消息保持原文。

## trouble.nvim

固定上游：`2013559c707ee997a205b29fb21cdde058bb9ad7`（Neovim 0.13.0）。

- 已接入：内置列表模式标题、面板提示与诊断显示投影。
- 边界：文件路径、符号名、自定义模式与原始诊断结构体保持原文。

## lualine.nvim

固定上游：`221ce6b2d999187044529f49da6554a92f740a96`（Neovim 0.13.0）。

- 已接入：`lualine.utils.mode` 编辑模式标签中文显示。
- 边界：文件名、分支名、用户自定义状态栏组件函数与原始模式码保持原文。

## render-markdown.nvim

固定上游：`d0eec75532054052517b493f70d9e804fb40a35c`（Neovim 0.13.0）。

- 已接入：`:checkhealth render-markdown` 健康检查报告与运行状态提示。
- 边界：Markdown 文档正文、代码块与外部解析器路径保持原文。

## lazydev.nvim

固定上游：`ff2cbcba459b637ec3fd165a2be59b7bbaeedf0d`（Neovim 0.13.0）。

- 已接入：库配置提示与状态通知中文化。
- 边界：Lua 工作区路径、插件名与 LSP 原始配置载荷保持原文。

## 新增适配器的要求

1. 在 `translations/adapters/` 新建模块，并在 `manifests/adapters/<id>.json` 声明入口。用 `make build-adapters` 更新维护索引。
2. 固定完整上游 commit，记录实际检查源码 hash 和公开/版本相关接缝依据。
3. 编辑对应 domain 的 PO，使用稳定 context 和真实 source reference；不从 fixture 编造产品条目。
4. 先写差分和负向契约，再实现。至少覆盖默认流程、重复 setup、晚加载、外部替换、模块换代、未知文本和 teardown。
5. 真实上游 smoke 与离线测试分离；缺固定源码时，显式 upstream 入口必须失败而不是以 SKIP 冒充通过。
