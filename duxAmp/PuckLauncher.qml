import QtQuick
import Quickshell
import qs.Services
import "AccountMatch.js" as AccountMatch

QtObject {
    id: root

    property var pluginService: null
    property string pluginId: "duxAmp"
    readonly property var daemon: PluginService.pluginDaemonInstances[pluginId] ?? null

    function getItems(query) {
        const q = String(query || "").trim();
        const accounts = daemon?.accounts ?? [];
        const current = daemon?.account;
        const scoped = AccountMatch.split(accounts, q);
        const target = scoped?.accounts.length === 1 ? scoped.accounts[0] : null;
        const tag = a => accounts.length > 1 ? a.name + " · " : "";
        const items = [];
        if (target && scoped.rest)
            items.push({
                "name": scoped.rest,
                "icon": "material:send",
                "comment": tag(target) + "Ask Puck · the reply arrives as a notification",
                "action": "ask:" + target.id + ":" + scoped.rest
            }, {
                "name": "New conversation: " + scoped.rest,
                "icon": "material:edit_square",
                "comment": tag(target) + "Start fresh, then ask",
                "action": "new:" + target.id + ":" + scoped.rest
            });
        else if (target && target.id !== current?.id)
            items.push({
                "name": "Switch to " + target.name,
                "icon": "material:switch_account",
                "comment": "Send Puck messages as " + target.name,
                "action": "account:" + target.id
            });
        if (q) {
            items.push({
                "name": q,
                "icon": "material:send",
                "comment": tag(current) + "Ask Puck · the reply arrives as a notification",
                "action": "ask:" + current?.id + ":" + q
            });
            if (!target)
                for (const a of accounts.filter(a => a.id !== current?.id))
                    items.push({
                        "name": "As " + a.name + ": " + q,
                        "icon": "material:switch_account",
                        "comment": "Ask Puck on " + a.name,
                        "action": "ask:" + a.id + ":" + q
                    });
            if (!target)
                items.push({
                    "name": "New conversation: " + q,
                    "icon": "material:edit_square",
                    "comment": tag(current) + "Start fresh, then ask",
                    "action": "new:" + current?.id + ":" + q
                });
        } else {
            items.push({
                "name": "Open Puck chat",
                "icon": "material:smart_toy",
                "comment": tag(current) + "Quick-ask window with the latest reply",
                "action": "quick"
            });
            for (const a of accounts.filter(a => a.id !== current?.id))
                items.push({
                    "name": "Switch to " + a.name,
                    "icon": "material:switch_account",
                    "comment": "Send Puck messages as " + a.name,
                    "action": "account:" + a.id
                });
            for (const m of (daemon?.messages ?? []).filter(m => m.role === "puck").slice(-5).reverse())
                items.push({
                    "name": m.text.split("\n")[0].replace(/[*_`#>]/g, "").slice(0, 120),
                    "icon": "material:content_copy",
                    "comment": tag(current) + "Copy Puck's reply",
                    "action": "copy:" + m.text
                });
        }
        return items.map((item, i) => Object.assign(item, {
                "categories": ["Puck"],
                "_preScored": 100000 - i
            }));
    }

    function executeItem(item) {
        if (!daemon || !item?.action)
            return;
        const [kind, ...rest] = item.action.split(":");
        const data = rest.join(":");
        switch (kind) {
        case "new":
        case "ask":
            {
                const sep = data.indexOf(":");
                const acc = data.slice(0, sep);
                if (kind === "new") {
                    daemon.setAccount(acc);
                    daemon.newChat();
                }
                daemon.ask(data.slice(sep + 1), "launcher", acc);
                break;
            }
        case "account":
            daemon.setAccount(data);
            ToastService.showInfo("Puck", "Sending as " + daemon.account.name);
            break;
        case "quick":
            daemon.quickOpen = true;
            break;
        case "copy":
            Quickshell.execDetached(["dms", "cl", "copy", data]);
            ToastService.showInfo("Puck", "Reply copied");
            break;
        }
    }
}
