import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import "AccountMatch.js" as AccountMatch

QtObject {
    id: root

    property var pluginService: null
    property string pluginId: "duxAmp"
    readonly property var daemon: PluginService.pluginDaemonInstances[pluginId] ?? null

    property var threads: ({})
    property var errors: ({})
    property bool stale: true
    property int pending: 0

    // NOTE: list lives only while the launcher is open; each open fetches fresh.
    property Connections launcherConn: Connections {
        target: PopoutService.dankLauncherV2Modal
        ignoreUnknownSignals: true

        function onDialogClosed() {
            root.stale = true;
            root.threads = {};
            root.errors = {};
        }
    }

    readonly property string wrapper: "cmd=$1; shift; if [ -n \"$cmd\" ]; then AMP_API_KEY=$(sh -c \"$cmd\") && [ -n \"$AMP_API_KEY\" ] || { echo \"token command failed\" >&2; exit 3; }; export AMP_API_KEY; fi; exec \"$@\""

    property Component fetchProc: Component {
        Process {
            id: proc

            property var done: null

            stdout: StdioCollector {
                id: out
            }
            stderr: StdioCollector {
                id: err
            }
            onExited: code => {
                proc.done(code, out.text, err.text);
                proc.destroy();
            }
        }
    }

    function cfg(key, dflt) {
        return String(pluginService?.loadPluginData(pluginId, key, dflt) || dflt).trim();
    }

    function accounts() {
        const list = (pluginService?.loadPluginData(pluginId, "accounts", []) || []).filter(a => a?.name);
        return list.length > 0 ? list : [
            {
                "name": "",
                "color": "",
                "tokenCommand": ""
            }
        ];
    }

    function refresh() {
        if (pending > 0)
            return;
        stale = false;
        const amp = cfg("ampCommand", "amp");
        for (const acc of accounts()) {
            const key = acc.name;
            const got = {
                "count": 0
            };
            const finish = (kind, code, stdout, stderr) => {
                if (code === 0) {
                    try {
                        got[kind] = JSON.parse(stdout);
                    } catch (e) {
                        got.error = "bad output from " + amp;
                    }
                } else {
                    got.error = (stderr.trim().split("\n").pop() || amp + " exited " + code).slice(0, 160);
                }
                if (++got.count < 2)
                    return;
                if (got.list && got.puck)
                    store(key, merge(got.list, got.puck));
                setError(key, got.error ?? "");
            };
            spawn(acc, [amp, "threads", "list", "--json", "--limit", "300"], (c, o, e) => finish("list", c, o, e));
            spawn(acc, [amp, "threads", "search", "author:me puck:true archived:false", "--limit", "100", "--json"], (c, o, e) => finish("puck", c, o, e));
        }
    }

    function spawn(acc, args, done) {
        pending++;
        const proc = fetchProc.createObject(root, {
            "command": ["sh", "-c", wrapper, "sh", acc.tokenCommand || ""].concat(args)
        });
        proc.done = (code, stdout, stderr) => {
            pending--;
            done(code, stdout, stderr);
            pluginService?.requestLauncherUpdate(pluginId);
        };
        proc.running = true;
    }

    function merge(list, puck) {
        const rows = puck.map(t => ({
                    "id": t.id,
                    "title": t.title,
                    "updated": t.updatedAt,
                    "puck": true
                }));
        const seen = new Set(rows.map(r => r.id));
        for (const t of list) {
            if (!seen.has(t.id))
                rows.push({
                    "id": t.id,
                    "title": t.title,
                    "updated": t.updated,
                    "repo": String(t.tree || "").replace(/\/+$/, "").split("/").pop()
                });
        }
        return rows;
    }

    function store(key, rows) {
        const next = Object.assign({}, threads);
        next[key] = rows;
        threads = next;
    }

    function setError(key, message) {
        const next = Object.assign({}, errors);
        next[key] = message;
        errors = next;
    }

    function ago(iso) {
        const s = Math.max(0, (Date.now() - Date.parse(iso)) / 1000);
        if (s < 60)
            return "now";
        if (s < 3600)
            return Math.floor(s / 60) + "m";
        if (s < 86400)
            return Math.floor(s / 3600) + "h";
        return Math.floor(s / 86400) + "d";
    }

    function dot(color) {
        const svg = "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24'><circle cx='12' cy='12' r='9' fill='" + color + "'/></svg>";
        return "data:image/svg+xml;utf8," + encodeURIComponent(svg);
    }

    function matches(t, words) {
        const text = [t.title, t.puck ? "puck" : t.repo, t.id].join(" ").toLowerCase();
        return words.every(w => text.includes(w) || AccountMatch.subsequence(w, text));
    }

    function threadItems(query) {
        if (stale)
            refresh();
        const accs = accounts();
        const multi = accs.length > 1;
        const scoped = AccountMatch.split(accs, query);
        const words = scoped ? scoped.rest.toLowerCase().split(/\s+/).filter(Boolean) : [];
        const rows = [];
        for (const acc of scoped ? scoped.accounts : accs) {
            const color = acc.color || String(Theme.primary);
            for (const t of (threads[acc.name] ?? []).filter(t => matches(t, words)))
                rows.push({
                    "t": t,
                    "acc": acc,
                    "color": color
                });
            if (errors[acc.name])
                rows.push({
                    "error": errors[acc.name],
                    "acc": acc,
                    "color": color
                });
        }
        rows.sort((a, b) => (b.t?.updated ?? "9").localeCompare(a.t?.updated ?? "9"));
        const items = rows.map((r, i) => {
            const meta = [multi ? r.acc.name : "", r.error ? "" : r.t.puck ? "Puck" : r.t.repo, r.error ? "" : ago(r.t.updated)].filter(Boolean);
            const item = r.error ? {
                "name": "Can't list threads: " + r.error,
                "icon": "material:error",
                "comment": meta.join(" · ") || "Check the Amp CLI and token command",
                "action": ""
            } : {
                "name": r.t.title || (r.t.puck ? "Untitled Puck conversation" : "Untitled thread"),
                "icon": r.t.puck ? "svg+corner:" + dot(r.color) + "|smart_toy" : "svg:" + dot(r.color),
                "comment": meta.join(" · "),
                "keywords": [r.t.id, r.acc.name, r.t.puck ? "puck" : r.t.repo].filter(Boolean),
                "action": "open:" + r.t.id,
                "categories": ["Threads"]
            };
            // NOTE: the launcher scores the whole query, account word included; keep our filter and recency order.
            if (scoped)
                item._preScored = 100000 - i;
            return item;
        });
        if (items.length === 0)
            items.push({
                "name": pending > 0 ? "Loading threads…" : "No threads",
                "icon": "material:hourglass_empty",
                "comment": scoped ? scoped.accounts.map(a => a.name).join(", ") : "",
                "action": "",
                "_preScored": 100000
            });
        return items;
    }

    function puckItems(query) {
        const q = String(query || "").trim();
        const accounts = daemon?.accounts ?? [];
        const current = daemon?.account;
        const scoped = AccountMatch.split(accounts, q);
        const target = scoped?.accounts.length === 1 ? scoped.accounts[0] : current;
        const text = scoped?.accounts.length === 1 ? scoped.rest : q;
        const tag = a => accounts.length > 1 ? a.name + " · " : "";
        const items = [];
        if (text) {
            items.push({
                "name": "Ask Puck: " + text,
                "icon": "material:send",
                "comment": tag(target) + "The reply arrives as a notification",
                "action": "ask:" + target?.id + ":" + text
            }, {
                "name": "New Puck conversation: " + text,
                "icon": "material:edit_square",
                "comment": tag(target) + "Start fresh, then ask",
                "action": "new:" + target?.id + ":" + text
            });
        } else if (target && target.id !== current?.id) {
            items.push({
                "name": "Switch Puck to " + target.name,
                "icon": "material:switch_account",
                "comment": "Send Puck messages as " + target.name,
                "action": "account:" + target.id
            });
        } else if (!q) {
            items.push({
                "name": "Open Puck chat",
                "icon": "material:smart_toy",
                "comment": tag(current) + "Quick-ask window with the latest reply",
                "action": "quick"
            });
            for (const a of accounts.filter(a => a.id !== current?.id))
                items.push({
                    "name": "Switch Puck to " + a.name,
                    "icon": "material:switch_account",
                    "comment": "Send Puck messages as " + a.name,
                    "action": "account:" + a.id
                });
            for (const m of (daemon?.messages ?? []).filter(m => m.role === "puck").slice(-3).reverse())
                items.push({
                    "name": m.text.split("\n")[0].replace(/[*_`#>]/g, "").slice(0, 120),
                    "icon": "material:content_copy",
                    "comment": tag(current) + "Copy Puck's reply",
                    "action": "copy:" + m.text
                });
        }
        return items.map((item, i) => Object.assign(item, {
                "categories": ["Puck"],
                "_preScored": 200000 - i
            }));
    }

    function getItems(query) {
        return (daemon ? puckItems(query) : []).concat(threadItems(query));
    }

    function executeItem(item) {
        if (!item?.action)
            return;
        const [kind, ...rest] = item.action.split(":");
        const data = rest.join(":");
        switch (kind) {
        case "open":
            {
                const url = cfg("ampUrl", "https://ampcode.com").replace(/\/+$/, "") + "/threads/" + data;
                Quickshell.execDetached(cfg("openCommand", "xdg-open").split(/\s+/).concat([url]));
                break;
            }
        case "new":
        case "ask":
            {
                const sep = data.indexOf(":");
                const acc = data.slice(0, sep);
                if (kind === "new") {
                    daemon?.setAccount(acc);
                    daemon?.newChat();
                }
                daemon?.ask(data.slice(sep + 1), "launcher", acc);
                break;
            }
        case "account":
            daemon?.setAccount(data);
            ToastService.showInfo("Puck", "Sending as " + daemon?.account.name);
            break;
        case "quick":
            if (daemon)
                daemon.quickOpen = true;
            break;
        case "copy":
            Quickshell.execDetached(["dms", "cl", "copy", data]);
            ToastService.showInfo("Puck", "Reply copied");
            break;
        }
    }
}
