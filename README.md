<div align="center">

# AI 额度 · AI Quota

**KDE Plasma 6 桌面小部件：一眼看清 Codex、Antigravity 与各 API 服务商的额度和用量**

简体中文 · [English](README.en.md) · [更新记录](CHANGELOG.md)

</div>

---

## 功能亮点

- **Codex / Antigravity 额度**：剩余比例、重置时间、积分余额，随应用窗口的打开和关闭自动显示或隐藏。
- **API 服务商用量**：内置 OpenAI、DeepSeek、OpenRouter，并支持任意提供 HTTPS GET JSON 接口的自定义服务。
- **会话信息栏**：小部件左下角和 Antigravity 输入框工具栏显示会话标题、上下文占用、输出速率、缓存命中率与 Token 明细。
- **Antigravity 实时中英切换**：不修改应用文件、无常驻守护进程，集成 [Antigravity-Hans](https://github.com/yuexps/Antigravity-Hans) 汉化词库。
- **高度可定制外观**：全局 / 标签两种布局，条形、圆环、水位三种进度样式，毛玻璃、纯色、半透明背景，低额度警告色。

## 支持的服务

| 服务 | 显示内容 | 数据来源 |
| --- | --- | --- |
| Codex | 账户额度窗口、剩余比例、重置时间、积分余额、单个会话 Token 统计 | Codex CLI 读取额度；`CODEX_HOME`（默认 `~/.codex`）的线程数据库和会话日志提供 Token 数据 |
| Antigravity | 配额组或模型的剩余比例、重置时间、单个会话 Token 统计 | 本地服务提供额度，本机 SQLite 提供 Token 数据 |
| OpenAI | 近 24 小时请求数、输入、输出和缓存命中 Token | `GET /v1/organization/usage/completions`，需组织管理员密钥 |
| DeepSeek | 各币种总余额 | `GET /user/balance` |
| OpenRouter | 账户剩余积分（美元） | `GET /api/v1/credits`，需有权读取积分的管理密钥 |
| 自定义服务 | 余额、额度、剩余比例及重置时间 | 供应商提供的 HTTPS GET JSON 接口 |

## 安装

**依赖**：KDE Plasma 6（含 Plasma5Support 的 `executable` 数据引擎）和 Python 3。Codex 需要可运行的 `codex` 命令，或 CachyOS 上 ChatGPT 桌面应用随附的 `/usr/lib/chatgpt/resources/codex`。

```bash
# 在项目目录运行
kpackagetool6 --type Plasma/Applet --install ./plasmoid
# 更新时改用 --upgrade
kpackagetool6 --type Plasma/Applet --upgrade ./plasmoid
```

安装后：右键桌面 → 进入编辑模式 → 添加小部件，搜索「AI 额度」或 `AI Quota` 并拖到桌面。也可在「添加小部件 → 从本地文件安装」中选择 `.plasmoid` 安装包。

## 快速上手

面板右上角、设置按钮左侧有两个应用图标，用于打开 **Codex** 和 **Antigravity**（悬停可见名称）。检测到应用窗口后显示对应卡片；关闭该应用的最后一个窗口后，小部件会移除卡片和会话栏，并取消正在运行的查询与重试。其他服务商继续独立刷新。应用已打开时再次点击图标，会通过 Plasma `TaskManager` 恢复并最大化窗口。

Codex 和 Antigravity 会先检查本地登录状态；未检测到登录账户时暂停自动刷新，登录后点击卡片刷新图标或重新打开应用即可恢复。Antigravity 确认已登录后才读取会话统计，明确判定未登录时也会停止启动重试。

## 刷新

在 **常规 → 账户刷新** 设置 Codex 和 Antigravity，在 **API 服务商** 列表的每一行设置对应服务商。

- 自动刷新默认开启，间隔 5 分钟，可调为 1–60 分钟。
- 关闭自动刷新后，点击卡片标题旁的刷新图标才会查询一次（标签模式下图标位于当前卡片右上角）。
- 同一服务商的手动刷新最少间隔 3 秒，请求在到期时调度。
- Antigravity 刚打开时额度服务可能仍在初始化，小部件会短间隔重试最多 4 次，重试期间暂缓显示启动错误；关闭窗口会取消后续重试。
- Codex 查询优先使用 Plasma 进程继承的 HTTPS 代理；没有代理环境变量时，通过 libproxy 的 `proxy` 命令解析桌面代理（含 KDE PAC）。结果仅用于小部件启动的 Codex 查询进程。

## 外观与布局

### 显示样式

在 **常规 → 额度显示 → 显示样式** 选择「全局」或「标签」：

- **全局**：默认显示全部服务商；可在 **卡片布局** 切换纵向或横向排列（默认横向，随宽度缩放并自动换行）。包含多项百分比额度的 Codex 和 Antigravity 卡片独占一行。鼠标悬停时拖动手柄出现在卡片右上角，拖动排序按小部件实例保存，也用于标签顺序。
- **标签**：顶部列出当前可用的服务商，点击标签查看额度和最近更新时间。Antigravity 与 Codex 同时显示时默认 Antigravity 在前。

### 进度样式

- 可选普通进度条（默认）、圆形进度、圆形水位。额度计算可选「剩余额度」或「已用量」，刷新后平滑过渡到新读数。
- 纯余额显示为独立金额卡片，可选 `¥`（默认）或 `$`。符号只影响显示，接口提供的币种仍单独标注，不做汇率换算。仅返回请求数或 Token 数的接口显示原始用量。
- 在 **常规 → 进度图形** 调整：条形粗细（默认 8）、圆环粗细（默认 7），范围均为 2–18 逻辑像素；圆环/水位直径默认 70，范围 52–120，增大后同组额度会按宽度换行。
- **进度颜色** 默认跟随 Plasma 主题高亮色，可用选色器或 `#RRGGBB` 自定义；清空或点「恢复主题色」即还原。
- 条形默认从左向右退去，圆环默认从顶部顺时针退去；水位的描边与水体共用同一颜色。

### 背景

在 **常规 → 背景** 可分别调整面板和卡片的效果（毛玻璃 / 纯色 / 半透明）、强度及颜色。默认均为毛玻璃，面板强度 `100%`，卡片 `80%`。

毛玻璃直接使用当前 Plasma 主题的底部面板素材（圆角、边线、半透明底色），并在各自圆角范围内模糊后方壁纸；卡片位于毛玻璃面板上时复用已模糊的背景。软件渲染或无法取得壁纸时，回退为主题的半透明边框和底色。

### 重置时间

在 **常规 → 额度显示 → 重置时间显示** 选择「倒计时」（默认）或「具体日期」。

- 具体日期按本地时区显示：今天只显示时分（如「重置于 21:20」），其他日期显示月日和时分。
- 倒计时使用 `d`、`h`、`m`、`s`，如 `1d 3h`、`2h 15m`、`6m 14s`、`45s`，面板可见时按当前精度更新；到期后显示「重置时间已到」，倒计时本身不会发起额度查询。

### 低额度警告

在 **常规 → 低额度警告** 调整阈值（默认 `10%`，设为 `0` 关闭）和警告色（默认 `#bb074e`）。实际剩余额度低于阈值时，进度图形与百分比使用警告色；「剩余额度」和「已用量」两种显示方式均按实际剩余额度判断。

## 会话信息

小部件左下角以相同格式显示 Codex 和 Antigravity 的会话标题、上下文占用、输出速率和缓存命中率，以及轮次与步数。悬停可查看完整标题、已用上下文 Token／总容量、累计 Token、未缓存输入、缓存读写和输出。Token 使用 K、M、B 缩写，缺少数据的指标显示 `—`。可在 **常规 → 额度显示** 关闭「显示左下角会话信息」。

- **轮询**：仅在应用窗口已打开且对应账户开启自动刷新、会话栏可见或已启用该客户端的工具栏会话信息时，才定期只读查询本机数据。默认每 2 秒检查一次，可在「账户刷新」分别调为 2–60 秒；记录无变化时自动延长间隔，无数据时至少间隔 10 秒。
- **会话匹配**：Codex 优先匹配当前打开的会话标题（未匹配时回退到最近更新的未归档主会话）；Antigravity 优先匹配当前浏览的会话 UUID，切换历史聊天即时更新。
- **速率**：Codex 按最近一次有计时的已完成轮次估算平均输出速率，速率前的 `~` 表示估算；Antigravity 按有有效耗时的请求计算，上下文容量带 `~` 表示使用模型参考容量。指标含义参考 [GravityBox 的会话 HUD 说明](https://github.com/Enzoo404/gravitybox/blob/HEAD/docs/CONVERSATION_STATUS_HUD_ARCHITECTURE.md)。

## Antigravity 实时中英切换与工具栏 HUD

参考 [Antigravity-Hans](https://github.com/yuexps/Antigravity-Hans)（MIT License）的零改包思路：不修改应用文件，无常驻后台进程。

1. 在 **常规 → 账户刷新** 开启「从小部件启动 Antigravity 时启用实时中英切换」，并设置默认语言。
2. 通过小部件启动 Antigravity 时，仅在 `127.0.0.1` 开启调试端口并按需注入汉化脚本。与上游一致，默认在窗口标题栏显示「中 / EN」按钮：单击切换语言，双击或右键打开选项，可改为右下角可拖动的悬浮圆钮；窗口过窄或无可用标题栏时自动改用圆钮。
3. 英文模式自动断开 `MutationObserver`，零开销；中文模式增量批处理渲染，并跳过编辑器、终端和代码块。
4. 开启「在 Antigravity 工具栏显示会话信息」（默认开启）后，输入框底部工具栏显示会话 HUD，悬停出现详情卡片；窗口重开或服务重启后自动补注。

### 会话内链接与文件

启用实时中英切换后，Antigravity 会话中的网页链接和文件／文件夹链接额外支持：

- **右键菜单**：文件显示「使用默认应用打开」「在文件管理器中打开」；网页链接显示「在默认浏览器中打开」「复制链接」。菜单语言跟随中英切换。
- **Ctrl + 左键**：网页用系统默认浏览器打开；文件用系统默认应用打开，文件夹用文件管理器打开；没有关联应用的文件会改为在文件管理器中定位。
- 文件由随 Antigravity 调试端口自动启动的轻量辅助进程 `antigravity_opener.py` 调用 `xdg-open` 打开，Antigravity 关闭约 30 秒后自动退出；仅响应 Antigravity 主界面的请求，且只打开本机已存在的文件，忽略 `.desktop`。辅助进程未运行时，右键或 Ctrl + 左键文件会退回为在文件管理器中显示。

当前内置词库同步自 Antigravity-Hans `v0.5.9`（适配 Antigravity `2.42.0`）。**自动更新**：在 **常规 → 账户刷新 → 汉化词库更新** 开启后（默认开启），Antigravity 打开时及每 6 小时，小部件会触发检查，但每 24 小时内只向 GitHub 上游请求一次 `VERSION`（检查失败也计入这一次）。该开关下方的「立即检查并更新」按钮可随时手动检查并更新，不受 24 小时限制，并显示结果。发现更高版本时下载 `antigravity-hans-overlay.js`，通过结构与 `node --check` 校验后保存到 `~/.config/plasma-ai-quota/antigravity-overlay/`，并立即重新注入运行中的 Antigravity；内置词库随插件升级到更高版本时则以内置为准。注意：这会把上游仓库 `main` 分支的脚本注入 Antigravity，不希望自动跟进时请关闭此项。命令行手动检查：`python3 plasmoid/contents/code/antigravity_i18n.py update zh --force`。如需扩展词条，在 `~/.config/plasma-ai-quota/antigravity-translations.json` 中添加 `{"English": "中文"}` 映射。

## 添加 API 服务商

### 图形界面

点击小部件上的齿轮 → **API 服务商** → **添加服务商**。表单依次为：服务商名称与刷新开关、接口类型与地址、自定义指标、API 密钥。

- 「域名或用量接口地址」可只填域名（如 `api.deepseek.com`）。检测或保存时，已知域名匹配 OpenAI、DeepSeek 或 OpenRouter 预设；其他域名会在同一域名下尝试常见 HTTPS 用量接口，成功后自动填入地址和指标。识别失败时可填完整 HTTPS 用量地址和指标映射。
- 「检测接口」只试读用量，不保存配置。编辑已有服务商且接口地址未变时，密钥留空会保留原密钥；密钥默认遮盖，显示后约 15 秒自动隐藏。
- 保存后点击 Plasma 设置窗口的「应用」更新列表。每个服务商有独立的「显示数据」开关（默认开启），关闭后对应卡片和标签隐藏，进行中的查询取消，自动刷新、手动刷新和接口检测均停用。
- 本地配置以 `0600` 权限原子保存；`providers.lock` 串行化多实例写入，写入中断留下的草稿会在下次保存时清理。

### 手动配置文件

将 `providers.example.json` 复制到 `~/.config/plasma-ai-quota/providers.json`（若设置了 `XDG_CONFIG_HOME`，则在该目录下的 `plasma-ai-quota/providers.json`）。把需要的条目设为 `"enabled": true`；条目可复制以添加多个账户或供应商，每个 `id` 须唯一。

```bash
mkdir -p ~/.config/plasma-ai-quota
cp -n providers.example.json ~/.config/plasma-ai-quota/providers.json
install -m 600 /dev/null ~/.config/plasma-ai-quota/deepseek.key   # 仅首次创建 DeepSeek 密钥文件时执行
```

将密钥作为唯一一行写入对应 `.key` 文件，再在小部件中点击刷新。`key_file` 可用相对配置目录的路径或绝对路径；也可用 `key_env` 指定对 Plasma 会话可见的环境变量名。密钥通过 HTTPS 的 `Authorization: Bearer` 请求头发送。

### 自定义指标

OpenAI 兼容协议只覆盖模型调用格式，余额和配额接口由各服务商自行定义，请从其文档取得地址和字段。`custom` 条目可配置多个 `metrics`：

| 字段 | 用法 |
| --- | --- |
| `label` | 显示名称 |
| `path` | 数值字段，如 `data.remaining` 或 `balance_infos.0.total_balance` |
| `unit` | 可选，货币或额度单位 |
| `scale` | 可选，显示值乘数，默认 `1` |
| `limit_path` | 可选，缩放后的 `path` 值除以此字段，显示剩余百分比 |
| `reset_path` | 可选，Unix 秒时间戳或带时区的 ISO 8601 时间 |

自定义服务的 `url` 指向额度查询接口；无需鉴权的接口可省略 `key_file` 和 `key_env`。可单独运行以下命令检查返回状态和解析结果：

```bash
python3 plasmoid/contents/code/quotas.py
```

## 致谢

- [CodexBar](https://github.com/steipete/CodexBar)：Codex 与 Antigravity 的数据来源和协议参考；界面和读取代码针对 Linux 与 Plasma 6 实现。
- [Antigravity-Hans](https://github.com/yuexps/Antigravity-Hans)：Antigravity 汉化词库与渲染引擎（MIT License）。
- [GravityBox](https://github.com/Enzoo404/gravitybox)：会话 HUD 指标说明。
