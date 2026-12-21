<div align="center">

# AI Quota · AI 额度

**A KDE Plasma 6 widget that shows your Codex, Antigravity and API-provider quotas and usage at a glance**

[简体中文](README.md) · English · [Changelog](CHANGELOG.md) (Chinese)

</div>

---

## Highlights

- **Codex / Antigravity quotas**: remaining percentage, reset time and credit balance; cards appear and disappear with the app windows.
- **API provider usage**: built-in OpenAI, DeepSeek and OpenRouter, plus any custom service exposing an HTTPS GET JSON endpoint.
- **Session info bar**: session title, context usage, output speed, cache hit rate and token breakdown, shown at the bottom-left of the widget and in Antigravity's composer toolbar.
- **Live EN/ZH switching for Antigravity**: no app files modified, no resident daemon; integrates the [Antigravity-Hans](https://github.com/yuexps/Antigravity-Hans) translation dictionary.
- **Highly customizable look**: global or tabbed layout, bar / ring / water-level progress, frosted-glass, solid or translucent backgrounds, low-quota warning color.

## Supported services

| Service | Shows | Data source |
| --- | --- | --- |
| Codex | Account quota windows, remaining %, reset time, credit balance, per-session token stats | Codex CLI for quotas; thread database and session logs under `CODEX_HOME` (default `~/.codex`) for tokens |
| Antigravity | Remaining % and reset time per quota group or model, per-session token stats | Local service for quotas, local SQLite for tokens |
| OpenAI | Requests, input, output and cached tokens over the last 24 h | `GET /v1/organization/usage/completions` (organization admin key) |
| DeepSeek | Total balance per currency | `GET /user/balance` |
| OpenRouter | Remaining credits in USD | `GET /api/v1/credits` (management key allowed to read credits) |
| Custom | Balance, quota, remaining % and reset time | Provider-supplied HTTPS GET JSON endpoint |

## Installation

**Requirements**: KDE Plasma 6 (with Plasma5Support's `executable` data engine) and Python 3. Codex needs a working `codex` command, or `/usr/lib/chatgpt/resources/codex` bundled with the ChatGPT desktop app on CachyOS.

```bash
# run from the project directory
kpackagetool6 --type Plasma/Applet --install ./plasmoid
# use --upgrade to update
kpackagetool6 --type Plasma/Applet --upgrade ./plasmoid
```

Then right-click the desktop → Enter Edit Mode → Add Widgets, search for "AI 额度" or `AI Quota`, and drag it onto the desktop. You can also pick the `.plasmoid` package via "Add Widgets → Install from Local File".

## Getting started

Two app icons sit at the top right of the panel, left of the settings button, for opening **Codex** and **Antigravity** (hover for names). A card appears once the app window is detected. When the app's last window closes, the widget removes its card and session bar and cancels running queries and retries; other providers keep refreshing independently. If the app is already open, clicking its icon restores and maximizes the window through Plasma's `TaskManager`.

Codex and Antigravity first check the local login state. With no logged-in account, auto-refresh is paused; sign in, then click the card's refresh icon or reopen the app. Antigravity session stats are read only after login is confirmed, and startup retries stop when it is clearly logged out.

## Refreshing

Configure Codex and Antigravity under **General → Account refresh**, and each API provider on its row in the **API providers** list.

- Auto-refresh is on by default, every 5 minutes, adjustable from 1 to 60 minutes.
- With auto-refresh off, click the refresh icon next to the card title to query once (in tab mode, the icon is at the top right of the current card).
- Manual refreshes of one provider are at least 3 seconds apart; requests are scheduled when due.
- Right after Antigravity starts, its quota service may still be initializing; the widget retries at short intervals up to 4 times and suppresses startup errors meanwhile. Closing the window cancels further retries.
- Codex queries prefer the HTTPS proxy inherited by the Plasma process; without proxy variables, the desktop proxy (including KDE PAC) is resolved with libproxy's `proxy` command. The result is used only by Codex query processes started by the widget.

## Appearance and layout

### Display style

Choose "Global" or "Tabs" under **General → Quota display → Display style**:

- **Global**: shows all providers; **Card layout** switches between vertical and horizontal (default; scales with width and wraps). Codex and Antigravity cards with several percentage quotas take a full row. A drag handle appears at the card's top right on hover; the order is saved per widget instance and also used for tab order.
- **Tabs**: lists available providers on top; click a tab to see its quota and last update time. When both are shown, Antigravity comes before Codex by default.

### Progress styles

- Plain bar (default), ring, or water-level ring. Values can show "remaining" or "used", with a smooth transition after each refresh.
- Pure balances appear as standalone amount cards with `¥` (default) or `$`. The symbol affects display only; the API's currency is still labeled and no exchange-rate conversion is done. Endpoints returning only request or token counts show raw usage.
- Under **General → Progress graphics**: bar thickness (default 8) and ring thickness (default 7), both 2–18 logical pixels; ring/water diameter defaults to 70, range 52–120 (larger values wrap quotas of the same group by width).
- **Progress color** follows the Plasma theme highlight by default; pick a color or enter `#RRGGBB`, or press "Restore theme color".
- Bars drain left to right and rings drain clockwise from the top by default; the water-level ring's stroke and water share one color.

### Background

Under **General → Background**, adjust effect (frosted glass / solid / translucent), strength and color for the panel and cards separately. Both default to frosted glass: panel strength `100%`, cards `80%`.

Frosted glass uses the current Plasma theme's bottom-panel asset (corners, border, translucent fill) and blurs the wallpaper behind each rounded shape; cards on a glass panel reuse the already-blurred background. With software rendering or no wallpaper access, the theme's translucent border and fill are used instead.

### Reset time

Under **General → Quota display → Reset time display**, choose "Countdown" (default) or "Exact date".

- Exact dates use the local time zone: today shows only the time (e.g. "Resets at 21:20"); other days show month, day and time.
- Countdowns use `d`, `h`, `m`, `s`, e.g. `1d 3h`, `2h 15m`, `6m 14s`, `45s`, updating at the displayed precision while the panel is visible. After the reset time it shows "reset time reached"; the countdown itself never triggers a quota query.

### Low-quota warning

Under **General → Low-quota warning**, set the threshold (default `10%`, `0` disables) and the warning color (default `#bb074e`). When actual remaining quota falls below the threshold, progress graphics and percentages use the warning color; both "remaining" and "used" modes judge by actual remaining quota.

## Session info

The bottom-left of the widget shows, in one format for Codex and Antigravity, the session title, context usage, output speed, cache hit rate, plus turn and step counts. Hover for the full title, used / total context tokens, cumulative tokens, uncached input, cache read/write and output. Tokens use K, M, B suffixes; missing metrics show `—`. Turn it off with "Show bottom-left session info" under **General → Quota display**.

- **Polling**: local data is read (read-only) periodically only while the app window is open and the account's auto-refresh is on, with the session bar visible or the client's toolbar session info enabled. Default every 2 s, adjustable from 2 to 60 s under "Account refresh"; the interval backs off when records are unchanged and is at least 10 s without data.
- **Matching**: Codex prefers the open conversation's title (falling back to the most recently updated unarchived main session); Antigravity prefers the conversation UUID being viewed. Switching history chats updates immediately.
- **Speed**: Codex estimates average output speed from the latest completed timed turn, and a leading `~` marks an estimate; Antigravity uses requests with valid durations, and a `~` on context capacity means the model's reference capacity is used. Metric definitions follow [GravityBox's session HUD notes](https://github.com/Enzoo404/gravitybox/blob/HEAD/docs/CONVERSATION_STATUS_HUD_ARCHITECTURE.md).

## Antigravity live EN/ZH switching and toolbar HUD

Based on the zero-patch approach of [Antigravity-Hans](https://github.com/yuexps/Antigravity-Hans) (MIT License): no app files are modified and no background daemon stays resident.

1. Under **General → Account refresh**, enable "Enable live EN/ZH switching when launching Antigravity from the widget" and set the default language.
2. When Antigravity is launched from the widget, a debug port is opened on `127.0.0.1` only and the translation script is injected on demand. As upstream, the "中 / EN" button is shown in the window title bar by default: click to switch language, double-click or right-click for options, where it can be changed to a draggable floating button at the bottom right; narrow windows or those without a usable title bar fall back to the floating button automatically.
3. English mode disconnects the `MutationObserver` for zero overhead; Chinese mode renders incrementally in batches and skips editors, terminals and code blocks.
4. With "Show session info in Antigravity toolbar" on (default), a session HUD appears in the composer footer toolbar with a hover detail card; it is re-injected automatically after the window reopens or the server restarts.

### Links and files in conversations

With live EN/ZH switching enabled, web links and file/folder links in Antigravity conversations gain:

- **Context menu**: files offer "Open with default app" and "Reveal in file manager"; web links offer "Open in default browser" and "Copy link". Menu language follows the EN/ZH switch.
- **Ctrl + left click**: web links open in the system default browser; files open with the system default app and folders in the file manager; files with no associated app are revealed in the file manager instead.
- Files are opened via `xdg-open` by a small helper, `antigravity_opener.py`, started automatically alongside the Antigravity debug port and exiting about 30 s after Antigravity closes. It only serves requests from Antigravity's main UI and opens only existing local files (`.desktop` is ignored). If the helper is not running, context-menu and Ctrl + click on files fall back to revealing them in the file manager.

The bundled dictionary is synced from Antigravity-Hans `v0.5.9` (targeting Antigravity `2.42.0`). **Auto-update**: with **General → Account refresh → Translation updates** on (default), the widget triggers a check when Antigravity opens and every 6 hours, but upstream `VERSION` is requested only once per 24 h (a failed attempt counts too). The "Check and update now" button under that option checks and updates on demand, ignoring the 24 h limit, and shows the result. If a newer version exists, `antigravity-hans-overlay.js` is downloaded, validated (structure and `node --check`), saved under `~/.config/plasma-ai-quota/antigravity-overlay/`, and re-injected into the running Antigravity; when the bundled dictionary is upgraded past the cached one, the bundled one wins. Note this injects script from the upstream repo's `main` branch into Antigravity; turn the option off if you do not want that. Command-line check: `python3 plasmoid/contents/code/antigravity_i18n.py update zh --force`. To add terms, put `{"English": "中文"}` mappings in `~/.config/plasma-ai-quota/antigravity-translations.json`.

## Adding an API provider

### Graphical UI

Click the gear → **API providers** → **Add provider**. The form has: provider name and refresh switch, endpoint type and address, custom metrics, API key.

- "Domain or usage endpoint" may be just a domain (e.g. `api.deepseek.com`). On detect or save, known domains match the OpenAI, DeepSeek or OpenRouter presets; other domains are probed for common HTTPS usage endpoints on the same host, and the address and metrics are filled in on success. If detection fails, enter the full HTTPS usage URL and metric mapping.
- "Detect endpoint" only trial-reads usage without saving. When editing an existing provider with an unchanged endpoint, a blank key keeps the old one; keys are masked and auto-hide about 15 s after being revealed.
- After saving, click "Apply" in Plasma's settings window to refresh the list. Each provider has its own "Show data" switch (on by default); turning it off hides its card and tab, cancels in-flight queries, and disables auto-refresh, manual refresh and endpoint detection.
- Local config is written atomically with `0600` permissions; `providers.lock` serializes multi-instance writes, and drafts left by interrupted writes are cleaned up on the next save.

### Manual config file

Copy `providers.example.json` to `~/.config/plasma-ai-quota/providers.json` (or `plasma-ai-quota/providers.json` under `XDG_CONFIG_HOME` if set). Set the entries you need to `"enabled": true`; entries can be duplicated for multiple accounts or vendors, and every `id` must be unique.

```bash
mkdir -p ~/.config/plasma-ai-quota
cp -n providers.example.json ~/.config/plasma-ai-quota/providers.json
install -m 600 /dev/null ~/.config/plasma-ai-quota/deepseek.key   # only when first creating the DeepSeek key file
```

Write the key as the only line of the matching `.key` file, then click refresh in the widget. `key_file` may be relative to the config directory or absolute; alternatively `key_env` names an environment variable visible to the Plasma session. Keys are sent over HTTPS in the `Authorization: Bearer` header.

### Custom metrics

The OpenAI-compatible protocol only covers model-call formats; balance and quota endpoints are defined by each vendor, so take the URL and fields from its docs. A `custom` entry can define several `metrics`:

| Field | Usage |
| --- | --- |
| `label` | Display name |
| `path` | Numeric field, e.g. `data.remaining` or `balance_infos.0.total_balance` |
| `unit` | Optional currency or quota unit |
| `scale` | Optional display multiplier, default `1` |
| `limit_path` | Optional; the scaled `path` value is divided by this field to show a remaining percentage |
| `reset_path` | Optional Unix-seconds timestamp or ISO 8601 time with time zone |

The custom service's `url` points to the quota endpoint; endpoints needing no auth can omit `key_file` and `key_env`. Run this to check the response status and parsing:

```bash
python3 plasmoid/contents/code/quotas.py
```

## Credits

- [CodexBar](https://github.com/steipete/CodexBar): data sources and protocol reference for Codex and Antigravity; the UI and reading code are implemented for Linux and Plasma 6.
- [Antigravity-Hans](https://github.com/yuexps/Antigravity-Hans): Antigravity translation dictionary and rendering engine (MIT License).
- [GravityBox](https://github.com/Enzoo404/gravitybox): session HUD metric notes.
