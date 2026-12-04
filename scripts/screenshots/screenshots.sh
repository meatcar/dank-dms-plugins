# usage: nix run .#screenshots
# Capture the README and registry screenshots in a headless sway + Dux Shell.
# Fake khal, amp, and Puck (scripts/screenshots/fake) supply the data.
# Writes <plugin>/screenshots/*.png and .github/assets/desktop.png. Takes about 4 minutes.
# SCREENSHOTS_KEEP=1 keeps the scratch dir, with raw captures in raw/.
set -euo pipefail

root=${FLAKE_ROOT:-$PWD}
fake=$root/scripts/screenshots/fake
scratch=$(mktemp -d -t dux-screenshots.XXXXXX)
raw=$scratch/raw
session=

export HOME=$scratch/home XDG_RUNTIME_DIR=$scratch/run
export XDG_CONFIG_HOME=$HOME/.config XDG_STATE_HOME=$HOME/.local/state XDG_CACHE_HOME=$HOME/.cache
export XDG_CURRENT_DESKTOP=sway XDG_SESSION_TYPE=wayland QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software
export WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 WLR_HEADLESS_OUTPUTS=1
export PATH=$fake:$PATH
cfg=$XDG_CONFIG_HOME/dms
state=$XDG_STATE_HOME/dms

# NOTE: a POSIX TZ that starts the clock at 10:11, so every run shows the same agenda.
offset=$(((10 * 3600 + 11 * 60 - $(date -u +%s) % 86400 + 86400) % 86400))
((offset <= 43200)) || offset=$((offset - 86400))
sign=-
((offset >= 0)) || sign=+ offset=$((-offset))
TZ=$(printf 'DUX%s%02d:%02d:%02d' "$sign" $((offset / 3600)) $((offset / 60 % 60)) $((offset % 60)))
export TZ

stop() {
  [[ -n $session ]] || return 0
  kill -- -"$session" 2>/dev/null || true
  wait "$session" 2>/dev/null || true
  session=
  chmod -R u+w "$XDG_RUNTIME_DIR"
  rm -rf "$XDG_RUNTIME_DIR"
}

cleanup() {
  stop
  if [[ -n ${SCREENSHOTS_KEEP:-} ]]; then
    echo "scratch kept in $scratch" >&2
  else
    chmod -R u+w "$scratch"
    rm -rf "$scratch"
  fi
}
trap cleanup EXIT

seed() {
  local extra=$1 calendar=$2
  mkdir -p "$cfg/plugins" "$state/plugins" "$XDG_CONFIG_HOME/sway"
  touch "$cfg/.firstlaunch" "$cfg/.changelog-2.1"
  for id in duxAmp calendarAgenda; do ln -sfn "$root/$id" "$cfg/plugins/$id"; done

  # NOTE: default bar from SettingsSpec, plus both plugin widgets.
  node -e '
const src = require("fs").readFileSync(process.argv[1], "utf8");
const start = src.indexOf("barConfigs: {");
const bars = Function("return " + src.slice(src.indexOf("[", start), src.indexOf("\n        ]", start) + 10))();
bars[0].centerWidgets = ["clock", "calendarAgenda", "weather"];
bars[0].rightWidgets = ["duxAmp", "clipboard", "cpuUsage", "memUsage", "notificationButton", "controlCenterButton"];
console.log(JSON.stringify({ configVersion: 42, barConfigs: bars, ...JSON.parse(process.argv[2]) }, null, 2));
' "$DMS_QML/Common/settings/SettingsSpec.js" "$extra" >"$cfg/settings.json"

  jq -n --arg puck "$fake/puck" --arg amp "$fake/amp" --argjson calendar "$calendar" '{
    duxAmp: {
      enabled: true, pythonCommand: $puck, ampCommand: $amp,
      accounts: [
        {name: "Work", color: "#4f8cff", tokenCommand: "echo work", apiTokenCommand: "echo x"},
        {name: "Personal", color: "#c678dd", tokenCommand: "echo personal", apiTokenCommand: "echo x"}
      ]
    },
    calendarAgenda: ({enabled: true, maxTitlePx: 300} + $calendar)
  }' >"$cfg/plugin_settings.json"

  jq -n --argjson now "$(($(date +%s) * 1000))" '{
    account: "work",
    histories: {
      work: [
        {role: "user", text: "What are my threads up to?", ts: ($now - 600000)},
        {role: "puck", text: "Two need you. **Capture registry screenshots** is waiting for approval to push, and **Fix qmlformat drift** is still running `nix flake check`. **Bump calendarAgenda to 0.17** finished 40 minutes ago.", ts: ($now - 590000)},
        {role: "user", text: "Approve the push, then start a thread to draft release notes for Dux Amp 0.8", ts: ($now - 120000)},
        {role: "puck", text: "Approved. I started **Release notes for Dux Amp 0.8** in an orb and will ping you when the draft is ready.", ts: ($now - 110000)}
      ],
      personal: [
        {role: "user", text: "Remind me what we planned for the climbing trip", ts: ($now - 86400000)},
        {role: "puck", text: "Saturday at the Gunks: leave 7:00, bring the 70 m rope and the new quickdraws.", ts: ($now - 86300000)}
      ]
    }
  }' >"$state/plugins/duxAmp_state.json"

  # NOTE: desktop widget positions are fractions of the output; sizes are pixels.
  jq -n '{desktopWidgetInstancePositions: {
    dw_cal: {_synced: {x: 0.414, y: 0.1, width: 440, height: 520}},
    dw_puck: {_synced: {x: 0.659, y: 0.1, width: 500, height: 520}}
  }}' >"$state/session.json"
}

start() {
  seed "$@"
  mkdir -p "$XDG_RUNTIME_DIR"
  chmod 700 "$XDG_RUNTIME_DIR"
  cat >"$XDG_CONFIG_HOME/sway/config" <<CFG
output HEADLESS-1 resolution 1920x1200 scale 1 bg #1d1b20 solid_color
default_border none
exec dms run --log-file $scratch/dms.log
CFG
  setsid dbus-run-session --config-file="$DBUS_SESSION_CONF" -- \
    sway -c "$XDG_CONFIG_HOME/sway/config" >>"$scratch/sway.log" 2>&1 &
  session=$!
  for _ in $(seq 60); do
    WAYLAND_DISPLAY=$(find "$XDG_RUNTIME_DIR" -maxdepth 1 -name 'wayland-[0-9]' -printf '%f\n' | head -1)
    export WAYLAND_DISPLAY
    [[ -n $WAYLAND_DISPLAY ]] && dms ipc call settings dump >/dev/null 2>&1 && break
    sleep 2
  done
  # NOTE: plugins load after IPC answers.
  sleep 15
}

shot() {
  sleep "${2:-3}"
  grim "$raw/$1.png"
}

ipc() { dms ipc call "$@" >/dev/null; }

crop() {
  magick "$raw/$1.png" -crop "$2" +repage -strip "$root/$3"
}

mkdir -p "$raw"

# NOTE: the call starts in 7 minutes, so its 5-minute reminder fires mid-session.
export KHAL_SOON=$(($(date +%s) + 420))
start '{}' '{"defaultView": "upcoming"}'
ipc widget toggle duxAmp
shot puck-bar
ipc widget hide duxAmp
ipc launcher openQuery ":amp "
shot amp-launcher 5
ipc launcher close
ipc dash open plugin_duxAmp
shot puck-dash 4
ipc dash close
ipc widget toggle calendarAgenda
shot agenda-bar
ipc widget hide calendarAgenda
ipc launcher openQuery ":cal "
shot cal-launcher 4
ipc launcher close
wait=$((KHAL_SOON - 300 + 15 - $(date +%s)))
((wait <= 0)) || sleep "$wait"
ipc notifications toggle
shot reminder
ipc notifications close
stop
unset KHAL_SOON

start '{"desktopWidgetInstances": [
  {"id": "dw_cal", "widgetType": "calendarAgenda", "name": "Agenda", "enabled": true, "config": {"syncPositionAcrossScreens": true}},
  {"id": "dw_puck", "widgetType": "duxAmp", "name": "Puck", "enabled": true, "config": {"syncPositionAcrossScreens": true}}
]}' '{}'
shot desktop 1
stop

crop puck-bar 740x600+1180+0 duxAmp/screenshots/bar.png
crop amp-launcher 680x660+620+275 duxAmp/screenshots/launcher.png
crop puck-dash 880x680+520+0 duxAmp/screenshots/dash.png
crop agenda-bar 800x400+560+0 calendarAgenda/screenshots/bar.png
crop reminder 540x250+690+250 calendarAgenda/screenshots/reminder.png
crop cal-launcher 680x660+620+275 calendarAgenda/screenshots/launcher.png
crop desktop 1280x720+640+0 .github/assets/desktop.png
