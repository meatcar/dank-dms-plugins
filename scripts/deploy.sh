# usage: deploy [--live] [pluginDir...]
# Point the running shell's plugins/<id> at this repo (dev), enable and reload.
# --live: point it back at the registry install recorded in <id>.meta, or
# remove the link if the plugin was never installed.
# Default: every top-level dir with a plugin.json.
set -euo pipefail

root=${FLAKE_ROOT:-$PWD}
dest=${XDG_CONFIG_HOME:-$HOME/.config}/dms/plugins
mkdir -p "$dest"

live=0
if [[ ${1:-} == --live ]]; then
  live=1
  shift
fi

if (($# == 0)); then
  mapfile -t dirs < <(find "$root" -mindepth 2 -maxdepth 2 -name plugin.json -printf '%h\n' | sort)
else
  dirs=()
  for arg; do dirs+=("$(realpath "$arg")"); done
fi

for dir in "${dirs[@]}"; do
  id=$(jq -r .id "$dir/plugin.json")
  link=$dest/$id
  if ((live)); then
    meta=$link.meta
    if [[ -f $meta ]]; then
      repodir=$(sed -n 's/^repodir=//p' "$meta")
      path=$(sed -n 's/^path=//p' "$meta")
      ln -sfn "$dest/.repos/$repodir${path:+/$path}" "$link"
    else
      [[ -L $link ]] && rm "$link"
    fi
  else
    ln -sfn "$dir" "$link"
    # NOTE: shell finds new plugin dirs via a file watcher, not on enable
    for _ in {1..30}; do
      [[ $(dms ipc call plugins status "$id") == PLUGIN_NOT_FOUND* ]] || break
      sleep 0.1
    done
    dms ipc call plugins enable "$id" >/dev/null
  fi
  dms ipc call plugins reload "$id" >/dev/null 2>&1 || true
  echo "$id: $(dms ipc call plugins status "$id") -> $(readlink "$link" 2>/dev/null || echo none)"
done
