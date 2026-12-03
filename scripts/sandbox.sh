# usage: sandbox [pluginDir...]
# Run a throwaway DMS inside nested niri inside bubblewrap.
# Fake $HOME and $XDG_RUNTIME_DIR live under $scratch; the host sees only
# what lands there. Default: every top-level dir with a plugin.json.
# SANDBOX=<name> selects the scratch dir (default: "default").
# SANDBOX_SEED=<dir> is copied over the fake $HOME (e.g. khal config + calendars).
set -euo pipefail

root=${FLAKE_ROOT:-$PWD}
name=${SANDBOX:-default}
scratch=$XDG_RUNTIME_DIR/dms-sandbox/$name
live=${XDG_CONFIG_HOME:-$HOME/.config}/dms
home=$scratch/home
cfg=$home/.config/dms

if (($# == 0)); then
  mapfile -t dirs < <(find "$root" -mindepth 2 -maxdepth 2 -name plugin.json -printf '%h\n' | sort)
else
  dirs=()
  for arg; do dirs+=("$(realpath "$arg")"); done
fi

case $scratch in */dms-sandbox/*)
  # NOTE: dms extracts its UI read-only into the runtime dir
  [[ ! -e $scratch ]] || chmod -R u+w "$scratch"
  rm -rf "$scratch"
  ;;
esac
mkdir -p "$cfg/plugins" "$home/.config/niri" "$scratch/run"

# NOTE: markers present = no first-launch wizard, no changelog popup
for f in settings.json plugin_settings.json .firstlaunch; do
  [[ -f $live/$f ]] && cp "$live/$f" "$cfg/$f"
done
cp "$live"/.changelog-* "$cfg/" 2>/dev/null || true
[[ -f $cfg/settings.json ]] || echo '{}' >"$cfg/settings.json"
[[ -f $cfg/plugin_settings.json ]] || echo '{}' >"$cfg/plugin_settings.json"
[[ -n ${SANDBOX_SEED:-} ]] && cp -rT "$SANDBOX_SEED" "$home"

for dir in "${dirs[@]}"; do
  id=$(jq -r .id "$dir/plugin.json")
  ln -sfn "$dir" "$cfg/plugins/$id"
  jq --arg id "$id" '.[$id] = ((.[$id] // {}) + {enabled: true})' \
    "$cfg/plugin_settings.json" >"$cfg/plugin_settings.json.new"
  mv "$cfg/plugin_settings.json.new" "$cfg/plugin_settings.json"
  if jq -e '.capabilities | index("dankbar-widget")' "$dir/plugin.json" >/dev/null; then
    jq --arg id "$id" '
      if (.barConfigs // []) == [] then . else
      .barConfigs[0] |= (
        if ([.leftWidgets, .centerWidgets, .rightWidgets] | flatten | any((.id // "") | . == $id or startswith($id + ":")))
        then . else .centerWidgets += [{id: $id, enabled: true}] end)
      end' "$cfg/settings.json" >"$cfg/settings.json.new"
    mv "$cfg/settings.json.new" "$cfg/settings.json"
  fi
  echo "sandboxed: $id"
done

cat >"$home/.config/niri/config.kdl" <<KDL
prefer-no-csd
hotkey-overlay { skip-at-startup; }
spawn-at-startup "dms" "run" "--log-file" "$HOME/dms.log"
binds {
    Mod+Shift+E { quit skip-confirmation=true; }
    Mod+Shift+Slash { show-hotkey-overlay; }
}
KDL

env_args=()
for var in HOME USER PATH TERM LANG LOCALE_ARCHIVE XDG_DATA_DIRS XDG_CONFIG_DIRS \
  XDG_RUNTIME_DIR WAYLAND_DISPLAY QML2_IMPORT_PATH QT_PLUGIN_PATH; do
  [[ -v $var ]] && env_args+=(--setenv "$var" "${!var}")
done

echo "scratch: $scratch"
echo "dms log: $home/dms.log"
bwrap_args=(
  --die-with-parent
  # NOTE: pid ns stays shared; dms ipc addresses the shell by pid from dms-*.pid
  --unshare-user --unshare-ipc --unshare-uts --unshare-cgroup
  --clearenv "${env_args[@]}"
  --setenv XDG_SESSION_TYPE wayland --setenv XDG_CURRENT_DESKTOP niri
  --setenv QT_QPA_PLATFORM wayland
  --ro-bind /nix /nix
  --ro-bind /etc /etc
  --ro-bind-try /bin /bin
  --ro-bind-try /usr /usr
  --ro-bind /run/current-system /run/current-system
  --ro-bind-try /run/opengl-driver /run/opengl-driver
  # NOTE: system bus only; no session bus, so gsettings/dconf can't reach the host
  --ro-bind-try /run/dbus/system_bus_socket /run/dbus/system_bus_socket
  # NOTE: /etc/resolv.conf symlinks here
  --ro-bind-try /run/systemd/resolve /run/systemd/resolve
  --proc /proc --dev /dev --dev-bind /dev/dri /dev/dri --ro-bind /sys /sys
  --tmpfs /tmp
  # NOTE: libdbus default system bus path is /var/run/dbus
  --symlink ../run /var/run
  --bind "$home" "$HOME"
  --ro-bind-try "$(readlink -f "$HOME/.nix-profile")" "$HOME/.nix-profile"
  --ro-bind "$root" "$root"
  # NOTE: runtime dir must have the same path inside and out; quickshell's
  # instance registry and dms-*.session store absolute paths
  --tmpfs "$XDG_RUNTIME_DIR"
  --bind "$scratch/run" "$scratch/run"
  --bind "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" "$scratch/run/$WAYLAND_DISPLAY"
  --setenv XDG_RUNTIME_DIR "$scratch/run"
)
exec bwrap "${bwrap_args[@]}" -- niri -c "$HOME/.config/niri/config.kdl"
