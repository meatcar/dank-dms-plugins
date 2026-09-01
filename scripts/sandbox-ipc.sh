# usage: sandbox-ipc <dms ipc args...>
# Address the sandboxed DMS instance from the host. SANDBOX=<name> selects it.
set -euo pipefail

run=$XDG_RUNTIME_DIR/dms-sandbox/${SANDBOX:-default}/run
display=$(cat "$run"/danklinux-*.session 2>/dev/null | head -1)
[[ -n $display ]] || {
  echo "no sandbox session in $run" >&2
  exit 1
}
XDG_RUNTIME_DIR=$run WAYLAND_DISPLAY=$display exec dms ipc "$@"
