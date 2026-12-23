# 兼容性与验证边界

## 支持范围

| 项目 | 支持口径 |
|---|---|
| Neovim | 0.12+；固定已验证组合包括 `0.12.6` 与 `0.13.0` |
| 安装/更新 | 内置 `vim.pack`；其他管理器不作为本项目的正式安装/更新路径 |
| 自动原生 gettext | Linux/glibc + LuaJIT；必须通过真实 MO 哨兵查询才算生效 |
| 中文 Help / Lua UI | 不依赖原生 FFI 能力；原生部分失败时独立降级 |
| nightly | CI 中仅作实验性预警，不形成稳定兼容承诺 |
| Windows、macOS、musl、无 FFI 构建 | 原生自动接线能力依赖本机环境，下表记录逐平台实测 |

| 环境 | 固定接入与回退 |
| --- | --- |
| Linux/glibc · 官方 0.12.6 | 固定源码、原生中文消息、中文 Help、Lua 界面与 SDK 2。 |
| Linux/glibc · Arch Linux 0.13.0 | 固定源码、原生中文消息（含 0.13 增补 227 条）、中文 Help、Lua 界面、17 个插件适配器与 LLVM 23.1.7 SDK 2。 |
| macOS arm64 · 官方 0.12.6 | 中文 Help、Lua 界面与 SDK 2。自动 gettext 保留系统行为。 |
| Windows · 官方 0.12.6 | 中文 Help、Lua 界面与 SDK 2 的上一可用平台基线见历史验证记录。 |
| Alpine/musl · 0.12.2 | 中文 Help、Lua 界面与 SDK 2 的上一可用平台基线见历史验证记录。 |
| Nightly | 实验性检查。固定源码摘要变化时相应显示面回退上游。 |

平台探针和 GitHub Actions 的实际结果见[验证记录](verification.md)。

## 机器清单代表什么

### 中文 Help

`manifests/help_inventory.json` 当前记录固定 0.12.6 runtime 的 135 篇文档：133 篇在编辑 manifest 中标为 `complete`，2 篇有证据地排除（`credits.txt`、`uganda.txt`）。项目自有 `nvim-zh.txt/.cnx` 不计入这 133 篇。

`complete` 表示维护者声明的翻译状态，并有 tag、示例块、链接、索引和固定上游摘要等结构契约。它不等于逐句语义审校，也不等于“全部 Neovim 已汉化”。运行时缺少中文 tag 时自然回退英文。

### 核心 gettext

固定上游目录有 1 985 条消息，其中 1 855 条上游已译、130 条上游空缺。本项目编辑源补充 118 条，另外 12 条由上游明确标注不翻译。

`manifests/native.json` 记录固定二进制的键核对。76 条匹配裸键，25 条同时需要带错误码前缀的键，2 条来自 runtime，15 条旧键未直接匹配。其中 12 条已在固定 Neovim 复现并以实际运行时键修复，3 条 ShaDa 旧键仍无可复现入口，清单保留固定源码定位。

合并 MO 使用 Neovim 原生 gettext 机制，从用户数据目录的已验证快照读取，不替换系统 MO。

## 第三方插件

| 插件 | 固定 commit | 已验证接缝边界 |
|---|---|---|
| which-key | `3aab2147e74890957785941f0c1ad87d0a44c15a` | preset、动态数量、底部提示、marks/Register 标签、通知、健康检查和 3 篇中文帮助 |
| Telescope | `1e1bab730218eaf97fce743be3f56e51075928ac` | 首开与动态标题、精炼、映射浮窗、Git 和 Register 提示、通知、操作输出、健康检查和 3 篇中文帮助 |
| nvim-tree | `6e539e91302d2e201b078a45d214177140134523` | 默认映射、通知、文件操作、文件信息、Window 选择、帮助浮窗、隐藏统计和 4 篇中文帮助 |
| nvim-dap | `cfa2d58f4537aca6ca83e2de1a0d9f1491121264` | 通知、选择器、REPL、输入、quickfix、健康检查、Widget、诊断前缀和 4 篇中文帮助 |
| nvim-dap-ui | `cc9dd33aade7f20bae414d0cba163bc60d4d4b43` | 固定渲染文案、映射、浮窗、选择器、Window 提示、通知和 3 篇中文帮助 |
| nvim-dap-view | `e5a14a9dbbf8ffe53b590adcc097a8e7f3dd4d60` | 监视、作用域、调试面板、键位、异常、Help 及 CodeLLDB 1.12.3 的固定显示标签 |
| lazy.nvim | `306a05526ada86a7b30af95c5cc81ffba93fef97` | `User LazyLoad` 生命周期桥接 |
| nvim-cmp | `fe29aba4117227a6df637bc41e4b4fb4e98864a0` | SDK 2。状态、配置弃用、自定义视图默认类别和完整中文 Help。原生候选与用户 formatter 输出保持上游值 |
| snacks.nvim | `882c996cf28183f4d63640de0b4c02ec886d01f2` | Dashboard preset 与启动页脚、Picker 内置标题、Input/Select 默认提示、Notifier/Bufdelete/Notify 提示及健康检查 |
| blink.cmp | `78336bc89ee5365633bcf754d93df01678b5c08f` | 模糊匹配库下载/构建/配置通知与健康检查 |
| cmake-tools.nvim | `782a254c62a61af1d4febddd0d6dbc5ea414a027` | CMake 构建/Target/预设交互提示、设置浮窗标题与通知 |
| aerial.nvim | `28fe6e822ae344544c379d60fcb13c9519a1f08a` | 大纲空状态/加载提示、帮助浮窗、映射描述、`:AerialInfo` 与通知 |
| gitsigns.nvim | `af9d944f1975414b5642cc189fb80af65f04d547` | Hunk/Blame/Diff 浮窗标题与帮助、Stage/Reset/Nav 提示及通知 |
| conform.nvim | `016802de402556da54c36bd7359b441266b01cdd` | `:ConformInfo` 信息窗口、格式化失败/超时/不可用通知与健康检查 |
| mini.nvim | `b8a0af521530f8ee68c738657429eab59de6a2ae` / `0ba9b9911720...` | `mini.statusline` 长模式标签、`mini.surround` 与 `mini.ai` 交互提示与反馈 |
| nvim-treesitter | `37e52c733ada9d8d544d53a763140ef1ba404353` / `adb5e8f64e96...` | `main` 分支解析器安装/编译/更新/卸载日志、报错与健康检查 |
| noice.nvim | `7bfd942445fb...` | `vim.notify`、`vim.lsp.buf.hover` 桥接路由、`window/showMessage` 空槽恢复与健康检查 |
| trouble.nvim | `2013559c707e...` | 诊断列表文本投影与通知展示（保留原始 `vim.Diagnostic`） |
| lualine.nvim | `221ce6b2d999...` | 默认模式组件显示标签（保留 `Mode.map` 与自定义组件） |
| render-markdown.nvim | `d0eec7553205...` | `:checkhealth render-markdown` 健康检查界面文案 |
| lazydev.nvim | `ff2cbcba459b...` | 加载/配置通知文案（不改动 LuaLS 补全与类型库） |

固定组合和实际检查的源码 SHA-256 见 `manifests/adapters/`。正式显示 API 与固定源码接缝的证据各自记录。详细范围和加载方法见[第三方插件适配](adapters.md)。

公开目录仅提供 SDK 2。0.3.0 继续读取本地已验证的 SDK 1 快照，已有用户可直接更新到 SDK 2。公开 SDK 1 附件已退出发行流程。

## 诊断、LSP 与外部工具

诊断与 LSP 适配按客户端、方法、诊断代码和显示文本匹配译文。诊断列表在 Neovim 0.12.6 / 0.13.0 的固定实现中使用列表专属 quickfixtextfunc 投影。原生补全候选字段沿用上游值，头文件来源只在能核对客户端与 include 编辑时投影文档浮窗。固定样例和真实服务器测试只统计实际验证的文本。原始 LSP 诊断、日志和外部编译器的 stdout/stderr 使用上游文本。

真实 clangd pull 的支持取决于服务器能力；不支持的方法要报告真实错误，不能把它写成成功。测试必须同时保留成功 pull 反例，避免用 `and/or` 之类表达式让已知消息断言失效。

声明工具目标的 clangd 汉化包使用 LSP `serverInfo` 与协议方法确认来源。固定身份包括 `clangd version 23.1.5 linux x86_64-pc-linux-gnu` 与 `clangd version 23.1.7 linux x86_64-pc-linux-gnu`。其他版本、身份缺失和方法未验证时沿用上游原文。包面板根据当前缓冲区的证据推荐版本，也支持显式选择、离线导入和本地回滚。

Clang 与 clang-tidy 的命令行显示在 Neovim 0.12.6 与 0.13.0 的 `:make`、`:lmake` 和列表回调上验证。固定二进制涵盖 Arch Linux `clang 23.1.5-1` 与 `clang 23.1.7` 的 Linux x86_64 构建。编译器和独立 clang-tidy 同时校验版本与二进制摘要。clangd 按连接的服务器 `serverInfo` 和已验证方法选择显示规则。同时提供 CTest、CMake、ASan/UBSan/TSan 与 GCC 诊断前缀的只读快速修复列表投影（不改动原始 `getqflist()` 与跳转位置）。Windows、macOS、其余 LLVM 版本和 Neovim nightly 的编译器显示未验证。相同自报版本的其他 CLI 二进制也需要摘要验证。逐工具范围、边界与实测结论见[覆盖清单](toolchain-coverage.md)。

编译器列表依赖标准文本诊断和可核对的源码片段。自定义诊断格式、关闭 caret 诊断以及无法确认的重映射位置会使用原文。GNU ld 和 GNU as 的实际命令及身份由 Clang 的 `-v` 输出和二进制摘要确认，子工具的文本独立于编译器词库。

## 验证与 SKIP 规则

- 默认 `make test` 是离线套件，包含真实本地 PTY 和临时 Git 仓库的 vim.pack 集成，不要求第三方源码或网络。
- `make test-upstream` 要求固定第三方源码目录真实存在；缺环境是未完成/失败，不得以 SKIP 退出成功。
- 真实 native/clangd 检查有独立显式入口。只有平台或版本确实不适用时才允许 SKIP；版本探测失败、空输出、超时和工具错误不得降级为 SKIP。
- CI 配置存在不等于 CI 已在本机或 GitHub 实际通过。没有实际执行的平台、版本或网络检查不列为 PASS。
- 当次重构的命令、结果和剩余限制记录在[验证报告](verification.md)；历史记录不作为当前通过凭证。
