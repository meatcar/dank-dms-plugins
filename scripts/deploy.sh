# usage: deploy [pluginDir...]
# Symlink plugins into the running shell, enable and reload them.
# Default: every top-level dir with a plugin.json.
set -euo pipefail

root=${FLAKE_ROOT:-$PWD}
dest=${XDG_CONFIG_HOME:-$HOME/.config}/DankMaterialShell/plugins
mkdir -p "$dest"

if (($# == 0)); then
  mapfile -t dirs < <(find "$root" -mindepth 2 -maxdepth 2 -name plugin.json -printf '%h\n' | sort)
else
  dirs=()
  for arg; do dirs+=("$(realpath "$arg")"); done
fi

for dir in "${dirs[@]}"; do
  id=$(jq -r .id "$dir/plugin.json")
  ln -sfn "$dir" "$dest/$id"
  dms ipc call plugins enable "$id" >/dev/null
  dms ipc call plugins reload "$id" >/dev/null
  echo "$id: $(dms ipc call plugins status "$id")"
done
