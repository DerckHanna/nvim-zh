# Changelog

本项目遵循语义化版本。

## [0.5.0] - 2026-12-23

### 新增

- **Neovim 0.13.0 全量支持（保留 0.12.6 双版本兼容）**：
  - 核心原生 gettext 补齐 Neovim 0.13.0 新增的 227 条 C 源码消息（`translations/native/neovim_013.po`，合并后 2,263 条消息、2,251 条已译）。
  - 中文帮助文档全量同步至 Neovim 0.13.0（136 篇活动文档 + 2 篇豁免原文档；新增 `zip.cnx`、`news-0.12.cnx`、`lua-async.cnx`、`vimscript.cnx`，下线已移除的 `pi_zip.cnx`，以真实 0.13.0 重建 `doc/tags-cn` 含 11,225 个标签，完整通过 tags / 示例块 / 链接 / 页脚等价校验）。
  - 内置 `nvim-ui.po` 补充 Neovim 0.13.0 `vim.pack`、LSP 单数空位置提示与 UI 文本，以及 CTest/CMake/Sanitizer/GCC 构建工作流摘要与分类译文。
  - 新增 `compiler/nvim-zh-ctest.vim`、`compiler/nvim-zh-sanitizer.vim` 与 `lua/nvim-zh/compiler.lua` 快速修复列表中文投影及 `quickfix_formatter` 公共入口，保留 `getqflist()` 原始数据与 `:NvimZhRaw` 原文查看。
- **LLVM 23.1.7 工具链覆盖（保留 23.1.5 兼容）**：
  - 在 `manifests/toolchain.json` 与 `manifests/upstreams.json` 登记固定 LLVM `23.1.7`（`clang` / `clang++` / `clangd` / `clang-tidy`）版本与 SHA-256，全量通过工具链覆盖门禁与真实 `clangd` 23.1.7 集成验证。
- **新增 5 个第三方插件 SDK 2 中文汉化包**（含完整适配器、PO 词表、契约与固定上游 PTY 测试）：
  - `noice.nvim`（通知桥接、`clangd` 悬浮标题与 LSP 消息显示、`:checkhealth noice`，并保持 `vim.notify` / `vim.lsp.handlers['window/showMessage']` 身份满足 Noice 健康检查）
  - `trouble.nvim`（面板标题与模式状态中文投影，保持原始条目路径与符号文本不变）
  - `lualine.nvim`（模式标签中文化，保留用户自定义组件与状态栏数据）
  - `render-markdown.nvim`（`:checkhealth render-markdown` 健康报告中文化）
  - `lazydev.nvim`（库加载状态与提示信息中文化）
- **新增 12 个已有插件适配器的 Neovim 0.13.0 目标（`nvim_0_13`）**：
  - 为 `aerial`、`blink-cmp`、`cmake-tools`、`conform`、`gitsigns`、`mini`、`nvim-dap`、`nvim-dap-ui`、`nvim-tree`、`nvim-treesitter`、`snacks`、`which-key` 增补 `0.13.0` 固定上游提交与源码 SHA-256 证据，同时保留 `0.12.6` `baseline`。
  - `blink-cmp` 补充 25 个 LSP 补全类别与 5 个补全来源译文，并支持对已先调用 `blink.cmp.setup()` 深拷贝后的实时菜单组件执行安全补丁与 `detach()` 还原。
  - `nvim-dap` 补充 `dap.progress.status` 状态中文化，完整通过真实 CodeLLDB 1.12.3 PTY 调试实测。
- **批量翻译工具与术语规范升级**：
  - 新增 `tools/translate_batch.py`（支持动态输出预算、原子断点、504 快速二分、受控并发与 429 退避、审计账本与离在线测试）。
  - 细化 `translations/glossary/zh_CN.toml`、`docs/translation-style.md` 与 `tests/contract/help/test_terminology.py` 的显示语境术语规范（统一为「缓冲区 / 窗口 / 寄存器 / 标签页 / 快速修复列表 / 位置列表 / 悬浮提示 / 代码操作 / 行内提示」），并批量重译历史冲突词条。

### 变更

- 升级 `lua/nvim-zh/{adapters/evidence,diagnostics,lsp,ui,plugins,tui,health,init}.lua`：支持双版本运行时源码与调用点行号校验，新增实时 handler 归属与桥接注册 API（`ui.register_bridge`、`ui.register_prompt_source`、`lsp.register_hover_bridge`、`diagnostics.format_diagnostic`、`compiler.quickfix_formatter`）。
- 升级 GitHub Actions CI 工作流（`test.yml` 与 `platform.yml`），在保留 `v0.12.6` 门禁的同时新增 `v0.13.0` 离线、固定上游矩阵与 macOS 平台探针。
- 公开包目录新增全部 23 个 `0.5.0` SDK 2 汉化包记录（5 个新插件 + 15 个已更新插件 + 3 个 Clang 工具包），并完整保留全部历史 `0.2.0` / `0.3.0` / `0.4.0` / `0.4.1` 发行记录。

### 修复

- 修复 `blink.cmp` 在 `VimEnter` 前完成 `setup()` 时补全菜单 `kind` / `source_name` 仍沿用英文默认函数的问题，同时保留用户自定义覆盖。
- 修复 `noice.nvim` 接管 `window/showMessage` 时因重绑 handler 引发的启动期健康检查红色告警。
- 修复 CTest/CMake/UBSan/TSan 快速修复解析中 `-- ` 前缀、`runtime error:` 剥离与 TSan 栈帧跳转格式匹配问题。

## [0.4.1] - 2026-11-22

### 新增

- 系统性盘点并补全 C++ 工具链（`clang` / `clang++`、`clangd`、`clang-tidy`）诊断与界面覆盖（对齐 LLVM `llvmorg-23.1.5`）：
  - `clangd` 词库新增 `Serialization`（62 条）与 `Frontend` 可达子集（57 条），覆盖增补至 6,782 条诊断、34,289 个展开形态（33,218 条目）。
  - 静态分析器 `analyzer_audit.json` 完成全部 205 个 `clang-analyzer-*` 检查项审计（新增 74 个 `alpha.*` 与 `debug.*` 检查，共 2,080 条源码核对消息，0 未审）。
  - 新增 `reviewed.clang-tidy` 的 `analyzer_note` 上下文（81 条 Core/建模通用路径说明）并补充 `clang-tidy` 转发与独立 `note` 回退匹配链，以及 `clang` 驱动无位置诊断的 `note`/`diagnostic` 回退匹配。

### 修复

- 修复 `clangd` 非 TableGen 诊断与 UI 键名：`Included header {header} is not used directly`、`No header providing "{symbol}" is directly included`、`Include {header}`/`Import {header}`、`Unknown {kind} key '{key}'` 等 `.clangd` 配置诊断、`Signature Help: clangd`、5 组 `IndexSymbol` `hover_kind` 键名与缺失项、`Show {kind} layout` / `remove '{text}'` / `insert '{text}'` / `Apply fix: {title}` 以及 5 处 `{0}` 占位符。
- 补全 `compiler/nvim-zh-clang.vim` 仅含行号的 `fatal error` 与 `remark` 解析格式。
- 公开包目录新增 `clang`、`clangd`、`clang-tidy` `0.4.1` SDK 2 发行包记录。

## [0.4.0] - 2026-11-22

### 新增

- 新增 8 个第三方插件的 SDK 2 中文（`zh_CN`）汉化包，包含完整适配器、PO 词表、契约测试与固定上游 PTY 对比测试：
  - `snacks.nvim`（dashboard、picker、notifier、input、bufdelete 与 `:checkhealth snacks`）
  - `blink.cmp`（模糊引擎构建/下载通知与 `:checkhealth blink.cmp`）
  - `cmake-tools.nvim`（构建/配置状态通知与构建类型/Target 选择提示）
  - `aerial.nvim`（`:AerialInfo` 信息面板与大纲窗口提示）
  - `gitsigns.nvim`（Hunk/Blame/Stage/Diff 提示消息与浮窗标题）
  - `conform.nvim`（`:ConformInfo` 展示窗口、格式化通知与 `:checkhealth conform`）
  - `mini.nvim`（`mini.statusline`、`mini.surround`、`mini.ai`、`mini.pairs`、`mini.icons`、`mini.tabline` 常用提示与模式标签）
  - `nvim-treesitter`（Neovim 0.12 `main` 分支解析器安装/更新日志与 `:checkhealth nvim-treesitter`）

### 变更

- 更新 `nvim-tree` 基线目标提交至 `6e539e91302d2e201b078a45d214177140134523`，同步发布 `nvim-tree` `0.4.0` SDK 2 汉化包并保留 `0.3.0` 兼容旧提交 `dbc9d96a`。
- 公开包目录新增 9 个 `0.4.0` SDK 2 发行包记录（8 个新插件 + `nvim-tree`），未改动插件与 Clang 工具包继续保留 `0.3.0` / `0.2.0` 发行记录。

## [0.3.0] - 2026-11-21

### 新增

- nvim-cmp 中文状态、配置弃用提示、自定义菜单默认类别和完整中文帮助。
- 状态面板按当前 Buffer 和各个 clangd 客户端显示文件状态及进度。

### 修复

- 按窗口和项目隔离 quickfix、location list 和编译器探测。按客户端、方法及 token 分别处理诊断与进度。
- 隔离 DAP 会话的 Scope 请求、渲染与 REPL 临时状态。浮窗标题保留用户自定义文本。
- 原生补全保留候选、编辑、回调和 resolve 数据。悬浮与签名使用有客户端来源证据的显示接缝。

### 变更

- 公开目录统一使用 SDK 2。七个插件包与三个 Clang 工具包发布独立的 `0.3.0` 版本，SDK 1 附件退出公开下载。
- SDK 2 安装与回滚继续校验附件摘要。插件入口或格式变化时，重启后一起切换实现和资源。

## [0.2.0] - 2026-11-21

### Added

- 在单一 `pack_store.lua` 验证边界内新增独立版本号 SDK 2 单层紧凑附件格式（支持 `tools/pack_assets.py --sdk 2`，纯数据包仅落盘 `artifact.json` 并在每次加载执行完整 SHA-256 与 UTF-8 校验）；候选 `0.2.0` 首用耗时降至 ~44 ms（-70%），并保留与已发布 SDK 1 的损坏回退、离线回滚及旧客户端 `sdk == 1` 自动兼容。
- 添加固定 LLVM 23.1.5 的 Clang 与 clang-tidy 汉化包、quickfix/location list 显示和原文查询。
- 增加 clangd 文件状态与 clang-tidy 转发诊断显示。工具身份、源码盘点、匹配记录和实际工作流详见 `docs/toolchain-coverage.md`。
- clangd 词库增加 LSP 服务器身份、版本和所用方法的兼容声明。C/C++ 状态显示回退原因。
- 增加中文 C/C++、pytest、Ruff 和 Git 冲突操作指南与实际终端对照。

### Changed

- 重构词库内存表示为按 `context` 两级索引与非破坏性 `overrides` 覆盖层，挂载后立即释放原始解码表，双域常驻 Lua 堆降低 71%（59.4→17.2 MiB）、RSS 降低 58%。
- 大工具词库按实际使用准备，编译器版本及摘要在后台验证。翻译检查与测试复用已解析输入和附件。工具链 PO 从单一编辑源生成，LLVM 23.1.4 与 23.1.5 均通过重复构建。
- 同步失败保留上一份有效配置和资源，取消回调在旧任务清理后交付。汉化包自动推荐需要目标兼容证据，历史版本仍可显式选择和离线回滚。

### Fixed

- 修复诊断 quickfix/location list 条目与 LSP 进度数据被翻译的问题。中文由列表和面板显示，列表查询、LspProgress、client.progress、fileStatus handler 和通用 LSP 回调保留上游数据。
- 修复 macOS 系统目录别名（`/var`、`/tmp`、`/etc`）路径下读取或导入汉化包被误判为符号链接的问题。
- 修复 12 个 Neovim 0.12.6 核心 gettext 键，补记 Windows、macOS 和 Linux/musl 回退验证。

## [0.1.0] - 2026-11-20

### Added

- `:NvimZh` 中文面板展示运行与安装版本、活动资源、翻译观察、脱敏缺失和健康检查。
- `:NvimZhPacks` 管理 clangd、which-key、Telescope、nvim-tree、nvim-dap、nvim-dap-ui 和 nvim-dap-view 的可选汉化资源。支持显式刷新官方目录、按需安装、更新、暂停、恢复、离线导入、回滚和卸载。
- 可选 `nvim-zh.json` 热配置，保存后自动校验并应用；坏配置保留上一份有效状态，删除文件恢复基础配置。
- 随包交付 MO、UI/诊断/LSP 目录、中文 Help 和预生成索引。vim.pack 确认更新后自动同步同一资源集，取消或候选损坏时保留旧集，包回退自动跟随。
- 当前会话冻结实现代码；纯资源更新直接生效，实现变化提示重启并在下次启动自动完成。
- 受支持 Linux/glibc + LuaJIT 环境自动绑定用户目录中的 MO，必要时异步准备私有 locale，不修改系统文件或子进程环境。
- `status()`、`stats()`、`missing()`、`open()`、`check()`、`refresh()` 结构化接口，以及 `translate()`、`register_catalog()`、`teardown()`。
- which-key 内置 preset/生成数量与通知、Telescope 初始及动态标题与通知、nvim-tree 默认映射与通知的固定上游适配。
- nvim-dap 的通知、结构化选择器、REPL 帮助、直接输入提示、quickfix/健康报告显示适配；nvim-dap-ui 的固定渲染文本、mapping 描述、浮窗标题、元素/Window 选择器与通知适配。两者均保留动态调试数据和原始协议行为。
- 精确通知 title 来源注册，保留插件前缀并避免公共 UI 二次翻译。
- 扩充 clangd 的 C++ 语法、类型、模板与警告译文，加入相关注释、诊断列表、代码操作、悬浮提示、原生补全和进度汉化。
- 按单元、公共契约、维护工具、集成、真实端到端和固定上游划分的测试入口，以及真实 PTY、vim.pack、native 和并发验证。

### Changed

- 公共入口、session、runtime、resources、native backend、status、health、TUI 和独立适配器按职责拆分；查询与渲染不再承担同步业务流程。
- Telescope 改为翻译初始标题显示投影，不再改写 picker 内部英文标题，保留 `to_fuzzy_refine` 行为。
- nvim-tree 覆盖默认 `on_attach` 和 lazy 先 setup 后 `LazyLoad` 的真实顺序，保留 `nvim-tree: ` 前缀及用户自定义描述。
- 外部函数替换与模块表换代分别处理；禁用、teardown 后重新启用也不抢回外部所有权。
- 静态统计只报告已加载目录条目数与本进程观察，不再把条目数包装成 100% 覆盖率；fixture 命中数不进入运行时能力指标。
- 最低支持版本统一为 Neovim 0.12+，安装和更新统一使用 vim.pack。
- README 精简为用户入口；配置、API、架构、适配、兼容性、测试和贡献流程分别维护，项目 Help 删除阶段性锚点。

### Removed

- 移除 `modules.help.vimcdoc` 和固定值 `terminology`。升级时从 Lua 与热配置删除这两个字段。

- 删除 `info()`、`show_info()`、`show_missing()`、`reload()` 及 `:NvimZhInfo`、`:NvimZhMissing`、`:NvimZhReload`；使用 `status()`、`missing()` 和 `refresh()`。
- `check()` / `refresh()` 改为直接接收可选 callback，不再保留无实际作用的 opts 参数；`open()` 同样不再接收空选项。
- 删除无生产调用方的 `nvim-zh` 内置 domain，以及 `Ready`、`Echo ready` 等只为早期 fixture 服务的交付条目；测试使用自己的目录或真实 Neovim 文本。
- 删除旧 `tests/phase*` 入口、手写原型测试、重复 fixture 自比较和 0.10 foundation 兼容入口。重要差分、负向、所有权、并发和真实交互契约迁往功能套件。
- 删除陈旧设计/实施进度叙述和未反映当次验证的通过宣传。历史兼容性声明不再替代当前验证。

### Fixed

- 使用普通 `vim.pack` 加载时自动记录固定上游模块的源码摘要；包更新后继续依据实际加载的模块代次决定能否投影。
- 隔离 which-key 与 Telescope 的健康报告翻译，修复同会话中互相覆盖。
- 修复 nvim-tree 中文帮助浮窗的显示列对齐，补齐浮窗映射说明及隐藏统计原因。
- 已格式化动态文本中的相邻占位符无法分离时安全回退，避免错配用户字段。

- 显式关闭原生接线时恢复原消息语言；原 LOCPATH 不可用时尝试系统 locale，最终失败明确报告 `restore_failed` 并保留重试状态。
- 原生启动或状态发布失败时补偿目录、Help、配置和资源状态，不再提交半套候选。
- 异步 locale 准备尊重外部 gettext 绑定和消息语言变化；pending check/refresh 在取代或 teardown 时明确取消。
- nvim-tree 默认映射原先完全绕过适配的问题，以及全角冒号破坏帮助页前缀解析的问题。
- 模块热重载后被误报为永久 `external_override` 的问题；同模块外部替换与真正模块代际变化分别处理。
- 测试隔离统一私有 XDG/TMP/日志目录并清理；修复 clangd 已知消息断言失效和并发快照未比较代次的问题。
- 首次多进程初始化数据目录时逐层创建并核对目录，修复中间父目录 EEXIST 导致单边同步失败的竞争。
