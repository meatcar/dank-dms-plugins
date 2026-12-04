# Dux Amp

Talk to [Amp](https://ampcode.com)'s Puck from DankMaterialShell without opening Amp.
`puck_bridge.py` (Python stdlib only) signs in with OAuth and calls the `puck` tool on
Amp's MCP server (`https://ampcode.com/mcp`).

## Surfaces

| Surface      | Open it                                    | Notes                                                         |
| ------------ | ------------------------------------------ | ------------------------------------------------------------- |
| Bar pill     | click; `dms ipc call widget toggle duxAmp` | chat popout; count of working threads. Right-click: quick ask |
| Launcher     | `:puck your question`                      | the reply arrives as a notification; recent replies copy      |
| Quick ask    | `dms ipc call duxAmp quick`                | Spotlight-style overlay with the last exchange                |
| Dash tab     | `dms ipc call dash open plugin_duxAmp`     | threads Puck started, then full chat history                  |
| Desktop card | add the Dux Amp desktop widget             | compact chat on the wallpaper                                 |

Other IPC: `dms ipc call duxAmp ask "text"`, `newChat`, `login`, `status`, `threads`,
`reply 1 "text"`, `steer 1 "text"`.

## Threads Puck starts

When Puck starts a thread, the plugin follows it through Amp's
[Threads API](https://ampcode.com/news/thread-creation-api). The dash tab lists these threads
with their state. Click a row to open the thread; the reply button sends it a message, and the
bolt toggle sends it as a steer. The bar pill shows how many threads are working. When a thread
finishes, waits for approval, or fails, a notification shows its last assistant message, with
an action that opens the thread. IPC `reply` and `steer` take the number from `threads` or a
thread ID.

The API needs a personal access token (Amp Settings → Access Tokens) with the scopes
`amp.api:threads:write`, `amp.api:threads.meta:read`, and `amp.api:threads.contents:read`.
Set a command that prints it, for example `op read op://…`, as "Threads API token command" on
each account, or in the plugin setting of the same name when there are no accounts. The
token is cached in `~/.local/state/dux-amp/threads.json` (mode 0600) and fetched again on a
401 or when the command changes.

The plugin follows only threads whose parent is a Puck conversation that this plugin sent
messages to (the last 20 per account). It polls every 10 s while a thread works, else every
60 s, and after each message to Puck.

### Threads API limits

Tested live in December 2026:

- Auth: the Sign in with Amp CLI client cannot get `amp.api:*` scopes (`invalid_scope`),
  device flow and token exchange are refused for it, and the CLI's own key gets 401. A PAT is
  the only way. The `amp` CLI refuses a PAT as `AMP_API_KEY`, so the Amp plugin's token command
  cannot be reused.
- `GET /user/threads` leaves out Puck conversations, but their child threads carry
  `parentThreadID` set to the conversation. It takes only `limit` (at most 100; more returns 400) and `cursor`; other filters are ignored. No rate-limit headers.
- `GET /threads/{id}/messages` returns the oldest first, at most 100 per page; page with the
  returned cursor. Content blocks include thinking, text, tool_use, and tool_result.
- `POST /threads/{id}/messages` works on orb threads (202 in about 2 s) and returns 404 on a
  Puck conversation. Unknown body keys return 400. `steer: true` is delivered after the
  running tool call ends, not during it.
- `agentState` changes fast: working about 2 s after a POST, idle about 3 s after a short turn.
- The MCP `puck` tool's structured result has `conversationID`, `url`, `replyHandle`,
  `status`, and `reply`. A started thread's ID appears only in the reply text, so the plugin
  finds threads by parent instead.
- Puck cannot start threads on runners, only orbs.

## Accounts

Add accounts in the plugin settings and click a swatch to pick its color. Each one signs in on its own and keeps its
own chat. The active account's color tints the bar icon, the account chips, and the quick-ask
border. Switch with the chips, Ctrl+Tab in any Puck text field, `:puck` → "Switch to …", or
`dms ipc call duxAmp account work` / `nextAccount`. In `:puck`, a first word that names an
account sends one message on it without switching (`:puck wrk deploy status?`); "As Work: …"
does the same from the list. Sign-in uses whichever Amp account your browser is
signed in to.

The [Amp](../amp) launcher (`:amp`) reads the same accounts.

Niri binds:

```kdl
Mod+P { spawn "dms" "ipc" "call" "duxAmp" "quick"; }
Mod+Shift+P { spawn "dms" "ipc" "call" "duxAmp" "nextAccount"; }
```

## Dictation

Puck windows take keyboard focus when they open, so a dictation tool's own shortcut (such
as Handy's) types into the Puck text field. Edit, then press Enter to send.

## Sign-in

The first message asks you to sign in in the browser. Tokens are in
`~/.local/state/dux-amp/state.json` (mode 0600). The default OAuth client is Amp CLI's
public client; set your own client ID metadata URL in the plugin settings to change it.
