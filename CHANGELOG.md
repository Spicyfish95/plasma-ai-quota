# 更新记录 / Changelog

> 各版本的变更与验证记录（中文，按版本号升序）。 / Per-version change and verification notes (in Chinese, ascending).

`0.3.37` 已在 CachyOS 的 Plasma 6 桌面验证会话栏。打开 Antigravity 后显示会话标题、上下文进度、速率和缓存命中率，关闭窗口后会话栏隐藏。

`0.3.38` 已在同一桌面验证 Antigravity 配额和会话栏随窗口开关显示或隐藏。已验证 Codex 启动链接和按应用筛选的查询逻辑。本机 Codex 额度接口未返回可展示的数据。

`0.3.39` 已在同一桌面确认两个应用图标显示在设置按钮左侧，额度卡片从标题栏分隔线下方开始。

`0.3.40` 已在 CachyOS 的 Plasma 6 桌面验证 Antigravity 冷启动后自动显示额度。定向测试覆盖启动失败、重试上限和成功后停止重试。

`0.3.41` 已在同一桌面确认卡片标题旁的刷新按钮。定向测试覆盖独立到期调度、手动刷新防重复、服务商配置无网络读取、单服务商查询和失败隔离。

`0.3.42` 定向测试覆盖 Antigravity 本地服务未就绪时保留启动重试，以及检测到未登录时停止重试、清除旧额度并跳过额度接口。

`0.3.43` 已在 CachyOS 的 Plasma 进程环境中验证 Codex 查询可通过系统代理返回两个额度窗口。定向测试覆盖已有代理、系统代理解析、直连和解析超时。

`0.3.44` 已在 CachyOS 验证 Plasma 加载及 Codex 四项用量数据。定向测试覆盖日期与倒计时切换、重置时间边界、Token 缩写和缓存命中率。

`0.3.45` 已在隔离的 Plasma 6 进程验证标签间距、卡片毛玻璃与面板模糊的独立切换、两款应用的会话栏和关闭窗口时的隐藏。定向测试覆盖 Codex 主会话筛选、缓存与速率计算、读取本机会话，以及 OpenAI API 的近 24 小时用量。

`0.3.46` 已用 MineColor 主题在 KWin 虚拟显示器验证壁纸模糊、透明圆角和移动后重新采样，也验证了软件渲染显示主题素材，以及面板和卡片可独立切换。

`0.3.47` 将当前的外观、额度布局和内置服务商顺序设为默认预设，已用全新 Plasma 实例核对默认值。API 账户配置和自定义排序保存在各自的本地配置中。

`0.3.48` 验证了会话栏可显示本机 Codex 客户端的完整会话名称。定向测试覆盖空名称和旧版数据库的回退。

`0.3.49` 已在隔离的 Plasma 6 实例验证「最近更新」在窄面板和会话栏显示或隐藏时均贴齐页脚右侧。

`0.3.50` 已在隔离的 Plasma 6 实例验证条形和圆环的阈值标注，覆盖剩余额度、已用量、方向切换和阈值关闭。

`0.3.51` 已在隔离的 Plasma 6 实例验证移除标注线后的低额度变色，覆盖条形、圆环、水位以及剩余额度和已用量模式。

`0.3.52` 已在隔离的 Plasma 6 实例验证常规设置的分组和配置绑定，以及内置与自定义服务商编辑表单的字段顺序。

`0.3.53` 已在 KWin 虚拟显示器比较修复前后的像素，验证服务商卡片和额度子卡片的毛玻璃圆角去除了外溢阴影。

`0.3.54` 已在隔离的 Plasma 6 实例验证本机 Codex 多请求会话能显示输出速率。定向测试覆盖重复用量记录、缺少首 Token 计时和计数器重置。

`0.3.55` 已在 KWin 虚拟显示器验证 Wayland 窗口关闭检测，并在隔离的 Plasma 6 实例验证请求与子进程退出、取消重试、API 独立刷新，以及重新打开后的恢复。后端定向微基准使用 4 MB Codex 日志和 2,200 条 Antigravity 记录，数据未变化时检查中位数约为 0.16 ms，完整解析分别约为 3 ms 和 27 ms。计时范围为后端读取，不含 Python 进程启动。

`0.3.56` 已在隔离的 Plasma 6 实例验证，更新额度时复用已有服务商卡片和标签。双卡片对比中，单个服务商刷新导致的卡片重建由 2 次降为 0 次。会话统计字段相同时复用现有读数，标签切换和移除服务商也已验证。

`0.3.57` 已验证强制中断服务商配置写入后，已有配置仍完整。下次保存会清理中断留下的写入草稿，并以 `0600` 权限原子替换配置。

`0.3.58` 小部件的按钮、截断的服务商标签和会话详情提示统一使用 Plasma 提示气泡配色，同时读取文字色和背景色。 离屏 QML 验证覆盖「设置」提示的文字、配色与尺寸。

`0.3.59` Codex 快捷入口移除 `codex://launch` 参数，避免进入依赖本地主机连接的深度链接启动流程。已验证 QML 和本机桌面入口命令。

`0.3.61` 修复 Codex 关窗后立即从面板重开时的启动竞争。窗口已经关闭但旧桌面进程仍在退出时，快捷入口最多等 20 秒再通过系统桌面入口启动。等待期间会显示忙碌状态，超时提示从托盘退出。已通过本机日志确认旧进程收到重开请求，并用隔离进程验证等待、超时和直接启动。

`0.3.62` 修复左下角会话栏在旧会话已删除或尚未产生用量时未切换到最新有效会话的问题。后端读取 Antigravity 与 Codex 会话时会跳过已终止、记录文件缺失或暂无用量数据的条目，顺延选取最新的有效活动会话。已在隔离临时数据库中验证跳过已终止、缺失文件、空记录及删除当前会话后的切换行为。

`0.3.66` 定向验证覆盖本地午夜的日期切换、倒计时各单位的临界值、中英文显示，以及面板隐藏和倒计时结束后的计时器停止。已在本机 Plasma 重载后检查小部件的运行日志。

`0.3.67` 优化会话轮询性能并修复三项界面问题：会话轮询改为先对现有候选会话的文件状态统一计算哈希，存在未产生用量的新会话或全部会话为空时不再每次重复打开并解析文件；修复标签模式点击切换后移除前置服务商导致选中标签与卡片错位；修复全部 API 服务商被隐藏且无打开应用时面板空白的问题；Codex 窗口打开后自动清除残留的启动超时提示。定向测试已覆盖候选会话未变更零读取、新会话产生用量切换、全空会话缓存、畸形日志行跳过、标签索引同步及 `qmllint` 检查。

`0.3.68` 修复三项边界问题：Codex 线程表 `title` 为空时不再触发异常，Antigravity 会话索引含异常 ID 时跳过该行继续读取后续会话；应用快捷启动成功后清除之前残留的全局启动失败提示；API 服务商配置页请求附带递增序号，避免超时重试时与旧命令源冲突。定向测试已覆盖空标题、异常 UUID、带序号配置读取及 `qmllint` 检查。

`0.3.69` 新增 Antigravity 实时中英切换功能（参考 [Antigravity-Hans](https://github.com/yuexps/Antigravity-Hans) 的零改包思路，不修改应用文件、无常驻后台守护进程）。可在 **常规 → 账户刷新** 开关「从小部件启动 Antigravity 时启用实时中英切换」并设置默认语言；启用后，通过小部件启动 Antigravity 会仅在 `127.0.0.1` 开启调试端口并按需注入轻量翻译脚本，小部件标题栏和 Antigravity 窗口内均提供「中 / EN」实时切换按钮（英文模式自动断开 `MutationObserver` 实现零开销，中文模式采用 `requestAnimationFrame` 增量批处理并跳过编辑器/终端/代码块）。如需扩展词条，可在 `~/.config/plasma-ai-quota/antigravity-translations.json` 添加 `{"English": "中文"}` 映射。定向测试已覆盖模拟 CDP WebSocket 注入、页面过滤、自定义词典合并、JS 语法与 `qmllint` 检查。

`0.3.70` 优化翻译单次命中缓存与应用窗口激活行为：Antigravity 翻译脚本为每个文本节点与属性记录最近处理值，已翻译节点、无需翻译节点及脚本自身写入均以 `O(1)` 跳过，并通过前缀预筛避免对普通文本执行正则匹配；Codex 与 Antigravity 已打开时，再次点击小部件标题栏图标改为通过 Plasma `TaskManager` 原生恢复并最大化窗口，不再重复触发 `kstart` 或 CDP 启动进程。定向测试已覆盖 Node.js 翻译缓存与中英切换回归及 `qmllint` 检查。

`0.3.71` 修复 Antigravity 2.0 实时翻译未匹配到目标页面的问题：补充匹配 `https://127.0.0.1` / `https://localhost` 页面并兼容 Electron 重写为空格分隔的 `/proc/<pid>/cmdline` 调试端口探测；移除小部件标题栏的语言按钮，将中英切换悬浮按钮统一放在 Antigravity 窗口右下角贴附显示（支持拖动、记忆位置及窗口缩放防越界）。已对本机运行中的 Antigravity（端口 `19222`）完成实测注入验证并通过 `qmllint` 检查。

`0.3.72` 集成 [yuexps/Antigravity-Hans](https://github.com/yuexps/Antigravity-Hans)（MIT License）完整的 `antigravity-hans-overlay.js` 词库与增量渲染引擎，覆盖 Antigravity `2.37.0` 全量设置页、模型、市场、智能体及权限面板文案，默认在窗口右下角挂载可拖动悬浮切换按钮，并优化 WebSocket 大包掩码发送性能。已对本机运行中的 Antigravity（端口 `19222`）实测验证，端到端注入耗时约 407 ms。

`0.3.73` 优化 CDP WebSocket 传输并修复三项边界问题：使用大整数位运算加速 600 KB 级脚本掩码（约 2.4 ms）；握手后保留同包粘连的 WebSocket 帧并支持分片响应拼接；冷启动注入超时（`targets == 0`）正确返回 `ok: false` 以便小部件提示错误；`focusAppWindow` 改为先激活恢复窗口再最大化，避免最小化状态下被窗口管理器忽略。定向测试已覆盖粘连帧、分片帧、掩码耗时及 `qmllint` 检查。

`0.3.74` 优化长时间持续运行功耗：`SessionPoller` 新增静置自动退避（连续 5 次无变化降频至至少 5 秒，连续 10 次降频至至少 15 秒，检测到新用量立即恢复设定间隔），大幅减少长时间挂机时的后台 Python 进程唤醒；圆形水位进度动画改为 20 FPS 定时步进（保持 2.5 秒波浪周期），降低软件 Canvas 重绘开销。定向测试已覆盖退避档位切换、自定义更长间隔保留、活跃恢复及 `qmllint` 检查。

`0.3.75` 丰富底部会话信息栏：后端新增对话轮次（`turns`）与步数（`steps`）统计（Antigravity 读取 `steps` 表总数及用户输入步数，Codex 统计 `task_started` 与 `token_count` 事件）；底部会话栏改为依次展示「轮次与步数 · 输出速率 · 累计 Token · 缓存命中率（保留 1 位小数）· 上下文进度条与百分比」，并在悬浮详情中同步展示「对话进度」。已通过本机 Antigravity 实测输出、Codex 单元测试及 `qmllint` 检查。

`0.3.76` 新增 Antigravity 输入框下方会话 HUD、自愈注入与 Plasma 底部迷你圆环样式：新增 `antigravity_hud.js` 并在 `antigravity_i18n.py` 增加 `ensure` / `hud` 轻量指令，Antigravity 窗口重新打开或服务端重启后自动检测并补注中文翻译与输入框下方会话 HUD（已注入时仅推送 ~200 B 增量数据，实测约 105 ms）；Plasma 小部件底部会话栏的上下文进度改为 15 px 迷你圆环，并补充时钟与数据库小图标。已完成本机实测注入、`node --check` 与 `qmllint` 验证。

`0.3.77` 将 Antigravity 会话 HUD 上移至输入框底部工具栏（`.agy-composer-footer` 中间空白区域，位于模型选择与权限/语音按钮之间），窄窗时自动裁剪防溢出，旧版布局仍回退至输入框下方。已在本机运行中的 Antigravity 实测生效并通过 `node --check` 检查。

`0.3.78` 在 **常规 → 额度显示** 新增「显示左下角会话信息」（`showSessionBar`，默认开启）开关。关闭后隐藏小部件左下角会话栏并停止 Codex 会话轮询；若启用了 Antigravity 实时中英切换，Antigravity 仍会继续为其输入框工具栏 HUD 同步会话数据。已通过 `qmllint` 与 `main.xml` 校验。

`0.3.79` 在 **常规 → 账户刷新** 新增「在 Antigravity 工具栏显示会话信息」（`antigravityShowHud`，默认开启）开关，关闭后立即移除 Antigravity 内的会话 HUD 并在同时关闭小部件会话栏时停止轮询；同时为 Antigravity 工具栏会话 HUD 增加深色毛玻璃悬停详情卡片，鼠标移入即时显示会话标题、对话进度、上下文占用、输出速率、缓存命中率、累计 Token、未缓存输入、缓存读写及输出明细。已完成本机实测注入、`node --check`、`py_compile` 与 `qmllint` 检查。

`0.3.80` 修复三项会话 HUD 边界问题：启动同步期间到达的首条用量改由 `pendingUsage` 暂存并在同步完成后立即补推，避免首次打开延迟显示 HUD；在 Antigravity 内切换中/英文时同步重绘工具栏 HUD 与详情卡片；窗口失焦或容器切页移除时自动隐藏悬停详情卡片防止残留。已通过 `node --check` 与 `qmllint` 检查。

`0.3.81` 优化 HUD 推送与渲染性能并修复空会话同步：`antigravity_i18n.py` 将注入探测与 HUD 更新合并为单次 WebSocket 连接和单条 CDP 调用（实测端到端 98.5 ms）；`antigravity_hud.js` 改为仅在鼠标移入或弹窗已显示时惰性构建详情 DOM，且仅在模式变化时写入容器样式；会话用量变为 `null` 时同步清空 Antigravity 工具栏 HUD。已通过本机实测、`node --check`、`py_compile` 与 `qmllint` 检查。

`0.3.82` 修复两项运行时回退与卸载问题：Antigravity `RetrieveUserQuotaSummary(forceRefresh: true)` 超时由 1.75 s 放宽至 5 s，超时后先回退读取 `forceRefresh: false` 的缓存分组额度（5h/周），避免网络稍慢时退化成逐模型列表；`antigravity_hud.js` 新增轻量挂载自愈观察器，切换深浅色主题或对话导致工具栏重建后 120 ms 内自动重挂会话 HUD。已完成单元测试、`node --check` 与本机实测验证。

`0.3.83` 新增 Codex 输入框工具栏会话 HUD 及开关配置：在 **常规 → 账户刷新** 新增「在 Codex 工具栏显示会话信息」（`codexShowHud`，默认开启）开关；从小部件启动 Codex 时在本地 `127.0.0.1:19223` 开启调试端口，通过单连接 CDP 仅注入轻量 HUD 脚本（不注入翻译脚本），在 Codex 输入框底部工具栏中间展示轮次/步数、速率、累计 Token、缓存命中率与上下文迷你圆环，支持浅/深色主题自适应与鼠标移入详情卡片；关闭开关后立即移除工具栏 HUD。已通过目标页过滤单元测试、`node --check`、`py_compile`、`main.xml` 与 `qmllint` 检查。

`0.3.84` 优化「常规」设置页排版：统一全页双列表单左列标签宽度并右对齐（遵循 KDE Kirigami 表单风格），将 Codex 与 Antigravity 拆分为清晰子分组，为各大区块补充 `Kirigami.Separator` 分隔线并统一单位标注（分钟/秒/px/%），保留全部原有配置项绑定。已通过 `qmllint` 零告警检查。

`0.3.85` 修复新建对话误显示上一条对话统计的问题：`session_usage.py` 为 Antigravity 会话结果补充 `id`（UUID）；`antigravity_hud.js` 校验当前页面路由与会话 ID，在 Antigravity 新建对话/未匹配对话及 Codex 新建聊天页自动隐藏工具栏 HUD，并在 SPA 路由切换时即时响应（隐藏态零定时开销）。已通过本机实测、`node --check` 与 `py_compile` 检查。

`0.3.86` 修复三项 HUD 注入与边界问题：`antigravity_hud.js` 重注时先断开旧 `MutationObserver` 避免残留旧闭包；`renderHud` 先校验用量与当前对话路由再执行 DOM/布局查询，消除隐藏态多余回流；`antigravity_i18n.py` 复用已有 CDP 端口启动超时时统一返回 `ok: false`。已通过 `node --check`、`py_compile` 与本机实测验证。

`0.3.87` 会话轮询只核对当前所选会话及可能替代它的较新候选。20 条候选的定向测试中，旧会话文件变化时，Codex 的文件状态检查从 20 次降为 1 次，Antigravity 从 40 次降为 2 次，两者均跳过当前会话的重复解析。已验证数据库临时锁定后能重试、较新的空会话产生用量后能切换，以及全部为空时能缓存结果。

`0.3.88` 修复收起 Plasma 面板弹层后客户端工具栏会话信息停止更新的问题。已在隔离的 KWin Wayland 和 Plasma 实例模拟应用开关，验证收起弹层仍可为已启用的工具栏更新、关闭工具栏后仅在会话栏可见时轮询，以及关窗后停止轮询并取消会话请求。

`0.3.89` 将 Codex 会话统计放到输入栏原生操作按钮下方。轮次、速率、Token 和上下文按组换行，悬停可查看完整统计。已用模拟输入栏在 Chromium 验证 738、343 和 246 像素下按钮不被挤压、统计不溢出，以及悬停和关闭行为。

`0.3.90` 将 Codex 输入栏的会话统计水平居中，窄栏换行后每行也居中。已用模拟输入栏验证三种宽度下的对齐和旧布局更新。

`0.3.91` 修复 Codex 输入栏工具栏重建后会话统计错位、输入框移除后悬浮详情残留的问题。统计更新会复用工具栏位置和指标图标。在含 50 个额外元素的 Chromium 模拟输入栏中，连续 10 次更新的元素尺寸读取从 550 次降至 20 次。定向验证覆盖读数和圆环更新、工具栏替换、输入框移除、三种宽度下的居中换行，以及 Antigravity 会话栏的语言切换和悬停详情。

`0.3.92` 修复超过 4 MiB 的 Codex 日志少算轮次和步数的问题。首次读取完整会话，后续从上次读完的记录继续，跨次读取也能计算整轮输出速率。已用超过 4 MiB 的日志验证追加、半行写入、异常用量记录、截断、替换和切换会话。游标只保存在小部件内存，关闭 Codex 窗口后清除。

`0.3.93` 服务商配置页超时或关闭时会中止待处理的本地 HTTP 请求。Qt Quick 模拟延迟响应验证了同类操作重试后只接受本次结果，同时打开两个配置页也各自使用独立的请求编号。

`0.3.94` 修复删除服务商确认框在 Qt Fusion 样式下的宽度绑定循环并将其归入 `popupState` 消除布局告警，同时修复会话查询瞬时超时或锁表（`result === null`）时误清空会话栏与工具栏 HUD 的问题。已验证长名称折行、全量 `qmllint` 检查与单元测试。

`0.3.95` 修复 Codex 新建会话仍显示上一条会话统计的问题：Codex 使用 `createHashRouter`（`pathname` 恒为 `/index.html`，真实路由在 `location.hash`），现已由 `session_usage.py` 附带线程 `id` 并在 `antigravity_hud.js` 校验 `#/(local|c|thread)/<uuid>` 与 `usage.id`，同时监听 `hashchange` 在点击「新聊天」时立即隐藏 HUD（同步升级注入版本标识 `centered-v3`）。已通过 Codex 单元测试、本机数据库实测与 7 组 hash 路由用例验证。

`0.3.96` 修复 Codex 冷启动时 HUD 首次注入早于页面就绪导致整个会话不显示的问题，并为 Codex 补全 `ca` / `remote` 会话路由前缀：`codexHudSync` 在首次注入返回失败时每 1.5 秒自动重试（最多 6 次，成功后停止，关窗取消）；版本标记升级至 `centered-v4`。已通过全路由用例、`node --check`、`py_compile` 与 `qmllint` 检查。

`0.3.97` 修复关闭后重开 Antigravity 偶发变回英文的问题：`scan_app_processes()` 判定主进程存活时排除 `--type=` 与 `--import=`（如 `sidecar_sdk` 后台 Node 进程），避免残留 sidecar 被误判为无调试端口的主窗口而回退到 `kstart` 丢弃 `--remote-debugging-port`。已通过进程过滤测试与 `py_compile` 检查。

`0.3.98` 修复 Codex 会话内不显示 HUD 的问题：Codex 对话路由使用前端 `clientThreadId`（`/local/<clientThreadId>`），不再与 `state_5.sqlite` 的 `threads.id` 做强一致比对，同时检查 `pathname` 与 `hash` 命中 `/local/`、`/c/`、`/ca/`、`/remote/`、`/thread/` 即显示，新建聊天与设置页仍自动隐藏（版本标记升级至 `centered-v5`）。已通过 8 组路由用例、`node --check` 与 `py_compile` 检查。

`0.3.99` 修复 Codex 内存路由导致会话内始终不显示 HUD 的问题：实测 Codex 桌面端（`app://-/index.html`）的 `pathname` 与 `hash` 均不随对话变化，现改为基于实际 DOM 快速判定——存在 `[data-testid="home-icon"]` 或输入框上方无消息段落时判定为新建聊天并隐藏，存在消息块时正常显示（版本标记升级至 `centered-v6`）。已在真实 Codex 应用（端口 `19223`）完成「已有会话 → 新聊天 → 切回已有会话」端到端实测并截图核验。

`0.3.100` 清理此前 Codex 路由探测残留的无效代码：移除 `session_usage.py` 中未使用的 Codex `threads.id` 查询与透传、`antigravity_hud.js` 中无效的 `hashchange` 监听以及 `antigravity_i18n.py` 中旧版悬浮按钮清理语句。已通过全部 Codex 单元测试、`node --check` 与 `py_compile` 检查。

`0.3.101` 修复在 Codex 和 Antigravity 中切换历史会话时会话统计与工具栏 HUD 不更新的问题：`session_usage.py` 通过本地 CDP `/json/list`（仅单次轻量 HTTP 请求，无需建立 WebSocket）读取当前浏览会话——Antigravity 直接提取 URL 中的 `/c/<uuid>`，Codex 读取当前页面标题（并支持由 Plasma 窗口标题 `--title` 兜底）优先匹配对应会话；`main.qml` 监听 KWin 窗口标题变化，切换会话时立即重置轮询退避并触发刷新。已通过新增切换会话单元测试、`qmllint`、`py_compile` 以及本机运行中的 Codex 与 Antigravity 实测验证。

`0.3.102` 性能排查与竞态修复：`antigravity_hud.js` 的 `MutationObserver` 在 Codex 已挂载 HUD 且工具栏未变化、无新建聊天图标时直接短路返回，消除流式输出期间每条 DOM 变更触发的 `querySelectorAll` 与 `getBoundingClientRect` 强制布局回流（版本标记升级至 `centered-v7`）；`antigravity_i18n.py` 新增默认调试端口直连快路径 `list_app_targets()` 并在 `/proc` 扫描前先按原始字节过滤进程名，避免每次 2 秒轮询重复扫描全部进程；`main.qml` 切换窗口标题时取消正在进行的旧会话查询再立即发起新查询，修复轮询进行中切换会话偶发丢更新的竞态。已通过单元测试、`node --check`、`py_compile` 与 `qmllint` 检查。

`0.3.103` 同步 [yuexps/Antigravity-Hans](https://github.com/yuexps/Antigravity-Hans) `v0.5.9`（提交 `800167f`，MIT License）的 `antigravity-hans-overlay.js`，词库与渲染引擎由适配 Antigravity `2.37.0` 升级至 `2.42.0`（指纹 `app-2.42.0-20261220-r4`），新增 2.38–2.42 版本的设置页、动态提示及确认项文案。通过 `node --check` 语法检查。

`0.3.104` 中英切换按钮默认显示方式与上游 Antigravity-Hans 保持一致：移除注入脚本强制的 `floating` 入口位置，默认在窗口标题栏显示「中 / EN」按钮（可在按钮选项中改为悬浮圆钮，窄窗自动回退）。已通过 `py_compile` 检查。

`0.3.105` 新增 Antigravity 会话内链接与文件的右键菜单（文件：使用默认应用打开 / 在文件管理器中打开；网页：在默认浏览器中打开 / 复制链接）及 Ctrl + 左键打开（网页走系统默认浏览器，文件走默认应用，文件夹或无关联应用的文件走文件管理器）。新增 `antigravity_links.js` 注入脚本与 `antigravity_opener.py` 辅助进程（通过 CDP `Runtime.addBinding` 接收请求，单实例锁，Antigravity 关闭约 30 秒后退出）；`antigravity_i18n.py` 抽出 `ws_connect`，快速同步增加链接脚本版本校验。定向测试覆盖路径解码与校验、默认应用回退、定位回退，并已在运行中的 Antigravity 实测右键菜单、定位、Ctrl + 左键文件夹。

`0.3.106` 内置汉化脚本支持上游版本检测与自动更新：新增 `antigravity_overlay.version` 记录内置版本，`antigravity_i18n.py update` 读取上游 `VERSION`，发现更高版本后下载 `antigravity-hans-overlay.js`，校验后原子写入 `~/.config/plasma-ai-quota/antigravity-overlay/` 并重新注入运行中的 Antigravity；24 小时限频，网络或校验失败时保持原脚本。设置页新增「汉化词库更新」开关（`antigravityAutoUpdate`，默认开启），Antigravity 打开及每 6 小时触发检查。定向测试覆盖新版下载生效、同版本限频、非法内容拒绝、旧缓存失效，并已对真实上游完成版本检测，`qmllint` 与 `main.xml` 校验通过。

`0.3.107` 汉化词库更新检查严格限为每 24 小时一次（检查失败也计入，避免离线时反复请求），并在设置页新增「立即检查并更新」按钮：强制忽略间隔，检查上游并立即安装、重新注入，同时显示「已更新到 / 已是最新 / 检查失败」。定向测试新增失败计入间隔且强制检查可重试，`qmllint` 通过。

`0.3.108` 全面检查（Python/JS/QML 语法与 `qmllint` 零错误、全部 13 项单元测试通过、`hud` 单次调用约 100 ms、辅助进程单实例）并修复一处问题：会话链接脚本此前会接管 Antigravity 内网页预览等非主界面页面的右键菜单与 Ctrl + 点击，现在仅在含 `electronNative` 的主界面生效，其他页面只写入同步标记（脚本版本 `links-v2`）。

`0.3.109` 全部代码审查（Python 后端、QML、HUD/链接脚本，上游 `antigravity_overlay.js` 除外）并修复：服务商列表读取失败或遇到临时配置错误后不再永久空白，改为 30 秒后自动重试；`request_json` 兼容 `HTTPException`（畸形响应归为连接错误）；Codex RPC 子进程提前退出时保留 `codex_rpc` 错误并避免关闭管道再抛异常；辅助进程忽略非对象载荷，不再因页面发来 `[]` 而断开；CDP WebSocket 帧长度上限 64 MB；`node --check` 超时也计入 24 小时检查间隔；缓存文件改用进程号临时名，避免并发更新互相覆盖。定向测试与 `qmllint` 通过。

`0.3.110` 修复 Antigravity 2.42（Electron 44 / Chromium 152）下通过小部件启动后汉化、会话栏和链接菜单失效：Chromium 在默认用户数据目录下会忽略 `--remote-debugging-port`，现改用 `~/.config/plasma-ai-quota/antigravity-userdata`（指向 `~/.config/Antigravity` 的符号链接）作为 `--user-data-dir` 启动，数据与登录状态不变。需完全退出 Antigravity 后经小部件重新启动生效；已验证非默认数据目录下调试端口正常监听，默认目录下不监听。

`0.3.111` 修复 Antigravity 中「中 / EN」入口默认显示为悬浮圆钮：注入脚本前先把入口位置初始化为用户在页面中保存的选择，未保存时默认「标题栏图标」，不再沿用页面残留的旧值。标题栏图标沿用上游 Antigravity-Hans 的实现，挂载在左上角导航簇（侧栏 / 后退 / 前进 / 搜索）之后。已通过调试端口在运行中的 Antigravity 验证图标出现在标题栏并截图确认；相关单元测试通过。

`0.3.112` 修复 Antigravity `2.42.0-2` 下小部件不显示额度且对话栏不显示对话信息：该版本将可执行文件与 Wayland 窗口 `app_id` 由 `antigravity` 改为 `antigravity-app`，导致 `TaskManager.TasksModel` 无法识别已打开的窗口，`antigravityWindowOpen` 恒为 `false`，进而跳过额度查询、会话统计与对话栏 HUD 注入。`main.qml` 的 `matchesApp` 与 `antigravity_i18n.py` 的 `scan_antigravity_processes` 现同时兼容 `antigravity` 与 `antigravity-app`。已通过 `qmllint`、`py_compile`、`scan_antigravity_processes` 与 `TaskManager` 实测，并升级安装本地小部件。

`0.3.113` 扫描 Antigravity `2.42.0-2` 客户端 `chrome.i18n` 与前端静态 UI 文案并新增内置补充词典 `antigravity_translations.json`（48 条缺失翻译）；同时改进上游汉化脚本更新逻辑：更新 `overlay.js` 时提取本地现有词条与 `preserved.json`，将上游未覆盖的本地翻译写入 `antigravity-overlay/preserved.json` 保留注入（上游已有或后续补齐的词条自动采用上游译文，用户个人 `antigravity-translations.json` 始终优先）。已通过单元测试、`py_compile`、实机重新注入与验证。

`0.3.114` 移除 Antigravity-Hans 上游自动/手动更新机制，改为完全本地管理（`antigravity_overlay.js` + `antigravity_translations.json` + 用户个人 `~/.config/plasma-ai-quota/antigravity-translations.json`），删除 `antigravity_overlay.version`、`antigravityAutoUpdate` 配置项、设置页更新按钮、`main.qml` 定时检查及 `antigravity_i18n.py` 的 `update`/联网下载代码；同时在 `antigravity_overlay.js` 中挂载 `chrome.i18n.getMessage` 代理（指纹 `app-2.42.0-20261221-local1`），解决 Antigravity `2.42.0-2` 通过 `electronNative.showContextMenu` 弹出原生右键菜单时 DOM 观察器无法汉化的问题。已通过 `node --check`、`py_compile`、`qmllint`、单元测试、`chrome.i18n.getMessage` 代理脚本模拟验证、升级安装本地小部件与重新打包（当前 Antigravity 未带调试端口运行，从小部件重启后即可实机生效并验证原生右键菜单）。

`0.3.115` 修复从小部件无法启动/连接 Antigravity：`0.3.114` 清理参数时误删了 `antigravity_i18n.py` 的隐藏参数 `--request-id`，而 `main.qml` 的 `command()` 会为所有脚本调用附加 `--request-id`，导致 `launch`/`set`/`ensure`/`hud`/`codex-hud` 全部报错退出（exit code 2）。已恢复 `--request-id` 并补充 CLI 回归测试，已升级安装并重新打包。

`0.3.116` 修复部分原生右键菜单仍显示英文：`main.js` 会在注入脚本之后重新赋值 `window.chrome.i18n = { ..., getMessage }`，导致 `0.3.114` 的一次性代理未挂到实际对象上。现改用 `Object.defineProperty(chrome, 'i18n', ...)` 拦截赋值并自动包裹 `getMessage`（指纹 `app-2.42.0-20261221-local2`），清理时还原原函数和属性描述符；同时从实机剩余未译短词中再补充 17 条到 `antigravity_translations.json`（共 65 条）。已通过 `node --check`、Node `vm` 拦截赋值测试、实机注入确认（`hooked: True`，`Copy Link`/`Archive`/`Restore` 均返回中文）以及升级安装与打包。

`0.3.117` 清理「中 / EN」按钮菜单中的 `Antigravity-Hans` 插件相关项：移除「检查汉化更新」「关于 Antigravity-Hans」「退出汉化注入」菜单项、悬浮提示中的 `（Antigravity-Hans）` 后缀、`RELEASES_URL` 及对应的弹窗/卸载引导代码，菜单仅保留「界面语言」「选项名保留英文」「入口位置」（指纹 `app-2.42.0-20261221-local3`）。已通过 `node --check`、实机注入、升级安装与重新打包。
