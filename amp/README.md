# Amp

Fuzzy-pick an Amp thread or Puck conversation in the launcher (`:amp`) and open it.

Lists come from the Amp CLI: `amp threads list` for threads and
`amp threads search "author:me puck:true archived:false"` for Puck conversations. Each
row shows the account's color, the repository or Puck, and the last update. Enter opens
`https://ampcode.com/threads/<id>` with `xdg-open`.

Accounts, colors, and token commands are shared with the [Dux Amp](../duxAmp) plugin, which must
be installed next to this one; either plugin's settings page edits them. A token command
prints an Amp access token (`AMP_API_KEY`) for that account, such as
`secret-tool lookup amp work`. Without one, the CLI's active account is used.

A first word that names an account filters to it: `:amp wrk login`, `:amp p`. It matches a
prefix or the letters in order, starting with the first (`p`, `pers`, `wrk`).

```kdl
Mod+T { spawn "dms" "ipc" "call" "launcher" "openQuery" ":amp "; }
```
