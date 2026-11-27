# Puck

Talk to [Amp](https://ampcode.com)'s Puck from DankMaterialShell without opening Amp.
`puck_bridge.py` (Python stdlib only) signs in with OAuth and calls the `puck` tool on
Amp's MCP server (`https://ampcode.com/mcp`).

## Surfaces

| Surface      | Open it                                  | Notes                                                    |
| ------------ | ---------------------------------------- | -------------------------------------------------------- |
| Bar pill     | click; `dms ipc call widget toggle puck` | chat popout. Right-click: quick ask                      |
| Launcher     | `:puck your question`                    | the reply arrives as a notification; recent replies copy |
| Quick ask    | `dms ipc call puck quick`                | Spotlight-style overlay with the last exchange           |
| Dash tab     | `dms ipc call dash open plugin_puck`     | full chat history                                        |
| Desktop card | add the Puck desktop widget              | compact chat on the wallpaper                            |

Other IPC: `dms ipc call puck ask "text"`, `newChat`, `login`, `status`.

## Accounts

Add accounts in the plugin settings and click a swatch to pick its color. Each one signs in on its own and keeps its
own chat. The active account's color tints the bar icon, the account chips, and the quick-ask
border. Switch with the chips, Ctrl+Tab in any Puck text field, `:puck` → "Switch to …", or
`dms ipc call puck account work` / `nextAccount`. In `:puck`, a first word that names an
account sends one message on it without switching (`:puck wrk deploy status?`); "As Work: …"
does the same from the list. Sign-in uses whichever Amp account your browser is
signed in to.

The [Amp](../amp) launcher (`:amp`) reads the same accounts.

Niri binds:

```kdl
Mod+P { spawn "dms" "ipc" "call" "puck" "quick"; }
Mod+Shift+P { spawn "dms" "ipc" "call" "puck" "nextAccount"; }
```

## Dictation

Puck windows take keyboard focus when they open, so a dictation tool's own shortcut (such
as Handy's) types into the Puck text field. Edit, then press Enter to send.

## Sign-in

The first message asks you to sign in in the browser. Tokens are in
`~/.local/state/puck-dms/state.json` (mode 0600). The default OAuth client is Amp CLI's
public client; set your own client ID metadata URL in the plugin settings to change it.
