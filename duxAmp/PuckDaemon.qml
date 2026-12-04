import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services

Item {
    id: root

    property var pluginService: null
    property string pluginId: "duxAmp"

    property var accounts: []
    property string accountId: ""
    readonly property var account: accounts.find(a => a.id === accountId) ?? accounts[0] ?? null
    readonly property color accountColor: account?.color || Theme.primary

    property var histories: ({})
    property var authStates: ({})
    property var freshNext: ({})
    readonly property var messages: histories[account?.id] ?? []
    readonly property string authState: authStates[account?.id] ?? "unknown"

    property var queue: []
    property var busyJob: null
    readonly property bool busy: busyJob !== null
    readonly property bool thinking: busy && busyJob.account === account?.id
    readonly property int queuedHere: queue.filter(j => j.account === account?.id).length

    property bool quickOpen: false

    property var threadLists: ({})
    property var threadErrors: ({})
    property var polling: ({})
    readonly property var followed: [].concat(...accounts.map(a => (threadLists[a.id] ?? []).map(t => Object.assign({
                "account": a.id,
                "color": a.color
            }, t))))
    readonly property int working: followed.filter(t => t.state === "working" || t.state === "starting").length
    readonly property string threadError: accounts.map(a => threadErrors[a.id]).filter(Boolean).join("; ")

    readonly property var lastReply: {
        for (let i = messages.length - 1; i >= 0; i--) {
            if (messages[i].role !== "user")
                return messages[i];
        }
        return null;
    }

    onPluginServiceChanged: {
        if (!pluginService)
            return;
        histories = pluginService.loadPluginState(pluginId, "histories", {}) || {};
        loadAccounts();
        setAccount(pluginService.loadPluginState(pluginId, "account", ""));
    }

    Connections {
        target: root.pluginService

        function onPluginDataChanged(changedId) {
            if (changedId === root.pluginId)
                root.loadAccounts();
        }
    }

    function cfg(key, dflt) {
        return pluginService ? pluginService.loadPluginData(pluginId, key, dflt) : dflt;
    }

    function slug(name) {
        return String(name).toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");
    }

    // NOTE: with no accounts configured, one unnamed account keeps the original state dir.
    function loadAccounts() {
        const list = (cfg("accounts", []) || []).filter(a => a?.name).map(a => ({
                    "id": slug(a.name),
                    "name": a.name,
                    "color": a.color || "",
                    "apiTokenCommand": a.apiTokenCommand || ""
                }));
        accounts = list.length > 0 ? list : [
            {
                "id": "",
                "name": "Amp",
                "color": "",
                "apiTokenCommand": cfg("apiTokenCommand", "")
            }
        ];
    }

    function findAccount(key) {
        key = String(key ?? "").trim().toLowerCase();
        const i = Number(key);
        if (key !== "" && Number.isInteger(i) && i >= 1 && i <= accounts.length)
            return accounts[i - 1];
        return accounts.find(a => a.id === slug(key) || a.name.toLowerCase() === key) ?? null;
    }

    function setAccount(id) {
        const next = accounts.find(a => a.id === id) ?? accounts[0];
        accountId = next.id;
        pluginService?.savePluginState(pluginId, "account", accountId);
        if (authStates[accountId] === undefined)
            refreshStatus(accountId);
    }

    function cycleAccount(step) {
        const i = accounts.findIndex(a => a.id === account?.id);
        setAccount(accounts[(i + (step || 1) + accounts.length) % accounts.length].id);
    }

    function setAuth(acc, state) {
        const next = Object.assign({}, authStates);
        next[acc] = state;
        authStates = next;
    }

    function bridgeEnv(acc) {
        const env = {};
        const map = {
            "clientId": "PUCK_CLIENT_ID",
            "mcpUrl": "PUCK_MCP_URL"
        };
        for (const key in map) {
            const value = String(cfg(key, "")).trim();
            if (value)
                env[map[key]] = value;
        }
        if (acc)
            env.PUCK_ACCOUNT = acc;
        const token = accounts.find(a => a.id === acc)?.apiTokenCommand;
        if (token)
            env.PUCK_TOKEN_COMMAND = token;
        return env;
    }

    function run(args, done, acc) {
        const dir = pluginService ? pluginService.getPluginPath(pluginId) : "";
        const proc = bridgeProc.createObject(root, {
            "command": [cfg("pythonCommand", "python3"), dir + "/puck_bridge.py"].concat(args),
            "environment": bridgeEnv(acc)
        });
        proc.done = done;
        proc.running = true;
    }

    function setHistory(acc, list) {
        const next = Object.assign({}, histories);
        next[acc] = list.slice(-60);
        histories = next;
        pluginService?.savePluginState(pluginId, "histories", histories);
    }

    function push(acc, role, text) {
        setHistory(acc, (histories[acc] ?? []).concat([
            {
                "role": role,
                "text": text,
                "ts": Date.now()
            }
        ]));
    }

    function refreshStatus(acc) {
        run(["status"], r => setAuth(acc, r.signedIn ? "signedIn" : "signedOut"), acc);
    }

    function login() {
        const acc = account.id;
        if (authStates[acc] === "signingIn")
            return;
        setAuth(acc, "signingIn");
        run(["login"], r => {
            setAuth(acc, r.signedIn ? "signedIn" : "signedOut");
            if (r.error)
                ToastService.showError("Puck sign-in failed", r.error);
        }, acc);
    }

    function ask(text, origin, acc) {
        text = String(text || "").trim();
        acc = acc ?? account.id;
        if (!text)
            return false;
        push(acc, "user", text);
        queue = queue.concat([
            {
                "text": text,
                "origin": origin || "ipc",
                "account": acc,
                "fresh": !!freshNext[acc]
            }
        ]);
        const fresh = Object.assign({}, freshNext);
        delete fresh[acc];
        freshNext = fresh;
        pump();
        return true;
    }

    function pump() {
        if (busy || queue.length === 0)
            return;
        const job = queue[0];
        queue = queue.slice(1);
        busyJob = job;
        run(["send"].concat(job.fresh ? ["--new"] : []).concat([job.text]), r => {
            busyJob = null;
            if (r.error) {
                push(job.account, "error", r.error);
                if (/sign in|signed in|login/i.test(r.error))
                    setAuth(job.account, "signedOut");
            } else {
                setAuth(job.account, "signedIn");
                push(job.account, "puck", r.reply || "(empty reply)");
            }
            if (shouldNotify(job))
                notify(job.account, r.error ? "Error: " + r.error : (r.reply || ""));
            pollThreads();
            pump();
        }, job.account);
    }

    function shouldNotify(job) {
        if (!cfg("notify", true))
            return false;
        if (job.account !== account?.id)
            return true;
        switch (job.origin) {
        case "quick":
            return !quickOpen;
        case "launcher":
        case "ipc":
            return true;
        }
        return false;
    }

    function notify(acc, text) {
        const name = accounts.length > 1 ? "Puck · " + (accounts.find(a => a.id === acc)?.name ?? acc) : "Puck";
        Quickshell.execDetached(["notify-send", "--app-name=Puck", "--icon=smart_toy", name, text.length > 400 ? text.slice(0, 400) + "…" : text]);
    }

    function pollThreads() {
        for (const a of accounts.filter(a => a.apiTokenCommand && !polling[a.id])) {
            const acc = a.id;
            setIn("polling", acc, true);
            run(["threads"], r => {
                setIn("polling", acc, false);
                setIn("threadErrors", acc, r.error ?? "");
                if (r.error)
                    return;
                setIn("threadLists", acc, r.threads);
                for (const t of r.threads.filter(t => t.lastMessage !== undefined))
                    notifyThread(acc, t);
            }, acc);
        }
    }

    function setIn(prop, key, value) {
        const next = Object.assign({}, root[prop]);
        next[key] = value;
        root[prop] = next;
    }

    function findThread(key) {
        key = String(key ?? "").trim();
        const i = Number(key);
        if (Number.isInteger(i) && i >= 1 && i <= followed.length)
            return followed[i - 1];
        return followed.find(t => t.id === key) ?? null;
    }

    function reply(key, text, steer) {
        const t = findThread(key);
        text = String(text || "").trim();
        if (!t || !text)
            return false;
        run(["reply", t.id, text].concat(steer ? ["--steer"] : []), r => {
            if (r.error)
                ToastService.showError("Reply to " + (t.title || t.id) + " failed", r.error);
            pollThreads();
        }, t.account);
        return true;
    }

    function openThread(t) {
        Quickshell.execDetached(["xdg-open", t.url]);
    }

    readonly property var stateLabels: ({
            "idle": "finished",
            "awaiting_approval": "needs approval",
            "error": "stopped on an error"
        })

    // NOTE: notify-send -A blocks until the notification closes and prints the clicked action.
    function notifyThread(acc, t) {
        if (!cfg("notify", true))
            return;
        const prefix = accounts.length > 1 ? (accounts.find(a => a.id === acc)?.name ?? acc) + " · " : "";
        const title = prefix + (t.title || "Thread") + " " + (stateLabels[t.state] ?? t.state);
        const body = t.lastMessage.length > 400 ? t.lastMessage.slice(0, 400) + "…" : t.lastMessage;
        Quickshell.execDetached(["sh", "-c", "[ \"$(notify-send \"$@\")\" = open ] && exec xdg-open \"$0\"", t.url, "--app-name=Puck", "--icon=smart_toy", "--action=open=Open thread", title, body]);
    }

    function newChat() {
        const acc = account.id;
        setHistory(acc, []);
        const fresh = Object.assign({}, freshNext);
        fresh[acc] = true;
        freshNext = fresh;
    }

    Component {
        id: bridgeProc

        Process {
            id: proc

            property var done: null

            stdout: StdioCollector {
                id: out
            }

            onExited: code => {
                const lines = out.text.trim().split("\n");
                let result = {};
                try {
                    result = JSON.parse(lines[lines.length - 1]);
                } catch (e) {
                    result = {
                        "error": code === 0 ? "bad bridge output" : "bridge exited " + code
                    };
                }
                if (proc.done)
                    proc.done(result);
                proc.destroy();
            }
        }
    }

    Timer {
        interval: root.working > 0 ? 10000 : 60000
        running: root.accounts.some(a => a.apiTokenCommand)
        repeat: true
        triggeredOnStart: true
        onTriggered: root.pollThreads()
    }

    LazyLoader {
        active: root.quickOpen

        QuickAsk {
            daemon: root
        }
    }

    IpcHandler {
        target: "duxAmp"

        function ask(text: string): string {
            return root.ask(text, "ipc") ? "queued" : "empty";
        }

        function quick(): string {
            root.quickOpen = !root.quickOpen;
            return root.quickOpen ? "open" : "closed";
        }

        function account(name: string): string {
            const acc = root.findAccount(name);
            if (!acc)
                return "unknown account; have: " + root.accounts.map(a => a.name).join(", ");
            root.setAccount(acc.id);
            return root.account.name;
        }

        function nextAccount(): string {
            root.cycleAccount(1);
            return root.account.name;
        }

        function newChat(): string {
            root.newChat();
            return "ok";
        }

        function login(): string {
            root.login();
            return root.authState;
        }

        function threads(): string {
            return JSON.stringify(root.followed.map((t, i) => ({
                        "n": i + 1,
                        "id": t.id,
                        "title": t.title,
                        "state": t.state,
                        "account": t.account
                    })));
        }

        function reply(thread: string, text: string): string {
            return root.reply(thread, text, false) ? "sent" : "unknown thread or empty text";
        }

        function steer(thread: string, text: string): string {
            return root.reply(thread, text, true) ? "sent" : "unknown thread or empty text";
        }

        function status(): string {
            return JSON.stringify({
                "account": root.account?.name,
                "auth": root.authState,
                "busy": root.busy,
                "queued": root.queue.length,
                "messages": root.messages.length,
                "threads": root.followed.length,
                "working": root.working
            });
        }
    }
}
