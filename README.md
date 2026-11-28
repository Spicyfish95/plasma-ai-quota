# AI 额度 · KDE Plasma 6

在桌面上查看 Codex 订阅额度、Antigravity 模型配额和 API 服务商用量。Codex 和 Antigravity 默认关闭，可在小部件齿轮 → **常规** 中启用。自动刷新默认间隔 5 分钟，只查询当前可用的账户和已配置的服务商。没有可用项目时，自动刷新暂停。首次加载、手动刷新或应用配置时会重新读取本地配置并检测已启用的账户。面板上的图标可以点击展开。

在 **常规 → 额度显示 → 显示样式** 可选择「全局」或「标签」。全局默认显示全部服务商，标签模式在顶部列出当前可用的服务商。服务商名称显示在标签上，卡片直接展示额度明细。点击标签可查看已读取的额度和最近更新时间。

进度样式可选普通进度条（默认）、圆形进度和圆形水位进度。旧版选用趋势图的实例会使用普通进度条。额度计算可选剩余额度或已用量。进度默认跟随 Plasma 主题高亮色，可自定义颜色，刷新后平滑过渡到新读数。纯余额显示为独立金额卡片，可选择 `¥`（默认）或 `$`。符号只影响显示，接口提供的币种仍单独标注，金额不做汇率换算。仅返回请求数或 Token 数的接口仍显示原始用量。

| 服务 | 显示内容 | 数据来源 |
| --- | --- | --- |
| Codex | 账户额度窗口、剩余比例、重置时间和可用积分余额 | 使用当前 ChatGPT 登录的 Codex CLI，通过 `account/rateLimits/read` 读取 |
| Antigravity | 配额组或模型的剩余比例和重置时间 | 使用正在运行且已登录的 Antigravity 本地服务 |
| OpenAI | 近 24 小时的模型请求数、输入和输出 Token | `GET /v1/organization/usage/completions`，需要组织管理员密钥 |
| DeepSeek | 各币种总余额 | `GET /user/balance` |
| OpenRouter | 账户剩余积分美元值 | `GET /api/v1/credits`，需要有权读取积分的管理密钥 |
| 自定义服务 | 余额、额度、剩余比例及重置时间 | 供应商提供的 HTTPS GET JSON 接口 |

## 安装

依赖 KDE Plasma 6（含 Plasma5Support 的 `executable` 数据引擎）和 Python 3。Codex 需要可运行的 `codex` 命令，或 CachyOS 上 ChatGPT 桌面应用随附的 `/usr/lib/chatgpt/resources/codex`。

在项目目录运行：

```bash
kpackagetool6 --type Plasma/Applet --install ./plasmoid
```

安装后，右键桌面 → 进入编辑模式 → 添加小部件，搜索「AI 额度」或 `AI Quota` 并拖到桌面。也可在「添加小部件 → 从本地文件安装」里选择 `.plasmoid` 安装包。更新时将命令的 `--install` 改为 `--upgrade`。

在 **常规 → 额度显示 → 进度颜色** 可打开选色器，或直接输入 `#RRGGBB`。点 Plasma 设置窗口的「应用」后，所有进度样式都会使用该颜色。清空颜色或点「恢复主题色」后，设置页色块和桌面进度图形统一使用 KDE 系统配色的高亮色。

在 **常规 → 额度显示 → 低额度阈值** 可设置剩余额度警示线，默认 `20%`，设为 `0` 可关闭。条形、圆环和圆形水位仅用图形刻度标出阈值。圆形水位的刻度是一条位于圆内对应水位高度的短横线。实际剩余额度低于阈值时，进度和百分比采用 Plasma 危险色。选择「已用量」时，警示线会换算为已用比例，例如剩余 `20%` 对应已用 `80%`。

## 添加 API 服务商

在全局模式下，**常规 → 额度显示 → 卡片布局** 可切换纵向或横向排列。横向排列会随可用宽度缩放，放不下时自动换行。包含多项百分比额度的 Codex 和 Antigravity 卡片独占一行，其他卡片按自身内容确定高度。鼠标悬停时，拖动手柄浮现在卡片右上角，标题高度保持固定。拖动排序后，顺序按小部件实例保存，也用于标签顺序。余额金额固定显示两位小数。

每项百分比额度的进度和文字放在一张白底圆角卡片内。普通进度条的填充从左向右退去，上方同一行左侧显示「剩余」或「已用」，右侧对齐百分比。重置信息在周期标题右侧右对齐。圆形和圆形水位样式左侧是圆形进度，圆内的「剩余」或「已用」位于百分比上方。右侧的周期标题和重置信息均右对齐。缺少重置时间时显示「无重置信息」。圆环百分比下降时，填充从顶部开始顺时针退去。Antigravity 同组额度共用组标题，进度之间留有间距，例如 Claude and GPT 的 `Five Hour` 在 `Weekly` 前面，较窄时自动换行。带额度分组的卡片独占一行。

点击小部件上的齿轮 → **API 服务商** → **添加服务商**。在「域名或用量接口地址」可只填域名，例如 `api.deepseek.com`。检测或保存时，已知域名会匹配 OpenAI、DeepSeek 或 OpenRouter 预设。其他域名会在同一域名下尝试常见 HTTPS 用量接口，成功后自动填入地址和指标。识别失败时，可填写完整的 HTTPS 用量地址和指标映射。

小部件面板使用白色背景和深色文字，服务商卡片及额度、余额和 API 用量卡片均以细边框和柔和阴影区分。最近更新时间显示在小部件右下角。

在 `API Key` 密码框输入密钥。编辑已有服务商且接口地址未变时，留空会保留原密钥。「检测接口」会试读用量，不会保存配置。保存后点击 Plasma 设置窗口的「应用」立即刷新，也可关闭设置后手动刷新。图形界面配置写入权限为 `0600` 的本地用户文件。

已保存的服务商显示在表格中，可以逐行编辑、删除或临时显示密钥。添加和编辑在弹窗内完成。检测结果会显示在弹窗中，保存成功后返回列表。密钥默认遮盖，显示后约 15 秒自动隐藏。自定义接口同时返回等值的 `remaining` 和 `balance` 时，余额只显示一次。

也可以将 `providers.example.json` 复制到 `~/.config/plasma-ai-quota/providers.json`。如设置了 `XDG_CONFIG_HOME`，则配置文件位于该目录下的 `plasma-ai-quota/providers.json`。把需要的条目设为 `"enabled": true`，条目可以复制以添加多个账户或供应商，每个 `id` 须唯一。

```bash
mkdir -p ~/.config/plasma-ai-quota
cp -n providers.example.json ~/.config/plasma-ai-quota/providers.json
install -m 600 /dev/null ~/.config/plasma-ai-quota/deepseek.key
```

仅在首次创建 DeepSeek 密钥文件时执行最后一行。将密钥作为唯一一行写入对应 `.key` 文件，再在小部件中点击刷新。`key_file` 可以使用相对配置目录的路径或绝对路径。也可用 `key_env` 指定密钥环境变量名，变量需要对 Plasma 会话可见。密钥通过 HTTPS 的 `Authorization: Bearer` 请求头发送。

OpenAI 兼容协议覆盖模型调用格式。账户余额和配额接口由服务商各自定义，应从其文档取得地址及字段。对 `custom` 条目，可配置多个 `metrics`，每条规则使用以下字段：

| 字段 | 用法 |
| --- | --- |
| `label` | 显示名称 |
| `path` | 数值字段，如 `data.remaining` 或 `balance_infos.0.total_balance` |
| `unit` | 可选，货币或额度单位 |
| `scale` | 可选，显示值乘数，默认为 `1` |
| `limit_path` | 可选，使用缩放后的 `path` 值除以此字段，显示剩余百分比 |
| `reset_path` | 可选，Unix 秒时间戳或带时区的 ISO 8601 时间 |

自定义服务的 `url` 指向额度查询接口。无需鉴权的接口可省略 `key_file` 和 `key_env`。可单独运行以下命令检查返回状态和解析结果：

```bash
python3 plasmoid/contents/code/quotas.py
```

Codex 与 Antigravity 的实现参考了 [CodexBar](https://github.com/steipete/CodexBar) 的数据来源和协议；界面和读取代码针对 Linux 与 Plasma 6 实现。
