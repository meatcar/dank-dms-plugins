#!/usr/bin/env python3
"""Talk to Puck through Amp's MCP server.

Every command prints JSON objects, one per line; the last line is the result.
Failures print {"error": "..."} and exit 1.

  puck_bridge.py login [--no-browser]   sign in via the browser (OAuth + PKCE)
  puck_bridge.py status                 {"signedIn": bool, ...}
  puck_bridge.py logout
  puck_bridge.py send [--new] TEXT      {"reply": "..."}; TEXT "-" reads stdin
  puck_bridge.py threads                {"threads": [...]}: threads Puck started here
  puck_bridge.py reply [--steer] ID TEXT  message a thread Puck started

The threads commands use Amp's Threads API with the personal access token that
$PUCK_TOKEN_COMMAND prints.
"""

import argparse
import base64
import hashlib
import http.server
import json
import os
import secrets
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

MCP_URL = os.environ.get("PUCK_MCP_URL", "https://ampcode.com/mcp")
# NOTE: Amp's own public CLI client; a CIMD URL of your own works the same way.
CLIENT_ID = os.environ.get(
    "PUCK_CLIENT_ID", "https://ampcode.com/oauth/cli-client-metadata.json"
)
STATE_PATH = os.path.join(
    os.environ.get("PUCK_STATE_DIR")
    or os.path.join(
        os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state"),
        "puck-dms",
    ),
    os.environ.get("PUCK_ACCOUNT", ""),
    "state.json",
)
ORIGIN = "{0.scheme}://{0.netloc}".format(urllib.parse.urlsplit(MCP_URL))
API_URL = os.environ.get("PUCK_API_URL", ORIGIN + "/api/v2")
TOKEN_COMMAND = os.environ.get("PUCK_TOKEN_COMMAND", "")
SETTLED = ("idle", "awaiting_approval", "error")
# NOTE: thread polls run beside sends; a shared file would lose rotated refresh tokens.
THREADS_PATH = os.path.join(os.path.dirname(STATE_PATH), "threads.json")
PROTOCOL_VERSION = "2025-06-18"
TIMEOUT = float(os.environ.get("PUCK_TIMEOUT", "600"))


class Fail(Exception):
    pass


def emit(**obj):
    print(json.dumps(obj), flush=True)


# --- state -----------------------------------------------------------------


def load_state(path=STATE_PATH):
    try:
        with open(path) as f:
            return json.load(f)
    except FileNotFoundError:
        return {}


def save_state(state, path=STATE_PATH):
    os.makedirs(os.path.dirname(path), mode=0o700, exist_ok=True)
    tmp = path + ".tmp"
    fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w") as f:
        json.dump(state, f)
    os.replace(tmp, path)


# --- http ------------------------------------------------------------------


def request(url, data=None, headers=None, form=False, timeout=30):
    body = None
    hdrs = dict(headers or {})
    if data is not None:
        if form:
            body = urllib.parse.urlencode(data).encode()
            hdrs["Content-Type"] = "application/x-www-form-urlencoded"
        else:
            body = json.dumps(data).encode()
            hdrs["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=body, headers=hdrs)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return r.status, r.headers, r.read()
    except urllib.error.HTTPError as e:
        return e.code, e.headers, e.read()
    except urllib.error.URLError as e:
        raise Fail(f"cannot reach {url}: {e.reason}") from e


def get_json(url):
    status, _, body = request(url, headers={"Accept": "application/json"})
    if status != 200:
        raise Fail(f"GET {url} -> {status}")
    return json.loads(body)


# --- oauth -----------------------------------------------------------------


def discover():
    u = urllib.parse.urlsplit(MCP_URL)
    origin = f"{u.scheme}://{u.netloc}"
    prm = get_json(f"{origin}/.well-known/oauth-protected-resource{u.path}")
    issuer = prm["authorization_servers"][0].rstrip("/")
    i = urllib.parse.urlsplit(issuer)
    return get_json(
        f"{i.scheme}://{i.netloc}/.well-known/oauth-authorization-server{i.path}"
    )


def pkce():
    verifier = secrets.token_urlsafe(64)
    digest = hashlib.sha256(verifier.encode()).digest()
    return verifier, base64.urlsafe_b64encode(digest).rstrip(b"=").decode()


def wait_for_code(redirect_uri, state, timeout):
    u = urllib.parse.urlsplit(redirect_uri)
    result = {}

    class Handler(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            q = urllib.parse.urlsplit(self.path)
            if q.path != u.path:
                self.send_response(404)
                self.end_headers()
                return
            params = dict(urllib.parse.parse_qsl(q.query))
            result.update(params)
            ok = params.get("state") == state and "code" in params
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.end_headers()
            msg = (
                "Signed in to Puck. You can close this tab."
                if ok
                else "Sign-in failed."
            )
            self.wfile.write(
                f"<!doctype html><title>Puck</title><p>{msg}</p>".encode()
            )

        def log_message(self, *_):
            pass

    try:
        server = http.server.HTTPServer((u.hostname, u.port or 80), Handler)
    except OSError as e:
        raise Fail(f"cannot listen on {u.hostname}:{u.port}: {e}") from e
    server.timeout = 1
    deadline = time.monotonic() + timeout
    with server:
        while "code" not in result and "error" not in result:
            if time.monotonic() > deadline:
                raise Fail("sign-in timed out")
            server.handle_request()
    if result.get("state") != state:
        raise Fail("sign-in state mismatch")
    if "error" in result:
        raise Fail(f"sign-in refused: {result.get('error_description') or result['error']}")
    return result["code"]


def login(open_browser):
    meta = discover()
    client = get_json(CLIENT_ID)
    redirect_uri = client["redirect_uris"][0]
    verifier, challenge = pkce()
    state = secrets.token_urlsafe(16)
    url = (
        meta["authorization_endpoint"]
        + "?"
        + urllib.parse.urlencode(
            {
                "response_type": "code",
                "client_id": CLIENT_ID,
                "redirect_uri": redirect_uri,
                "code_challenge": challenge,
                "code_challenge_method": "S256",
                "state": state,
                "scope": "openid offline_access",
                "resource": MCP_URL,
            }
        )
    )
    emit(event="authorize", url=url)
    if open_browser:
        subprocess.Popen(
            ["xdg-open", url], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL
        )
    code = wait_for_code(redirect_uri, state, timeout=300)
    status, _, body = request(
        meta["token_endpoint"],
        {
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": redirect_uri,
            "client_id": CLIENT_ID,
            "code_verifier": verifier,
            "resource": MCP_URL,
        },
        form=True,
    )
    if status != 200:
        raise Fail(f"token exchange failed ({status}): {body[:200].decode(errors='replace')}")
    state_obj = {"client_id": CLIENT_ID, "token_endpoint": meta["token_endpoint"]}
    store_tokens(state_obj, json.loads(body))
    save_state(state_obj)
    emit(signedIn=True)


def store_tokens(state, tok):
    state["access_token"] = tok["access_token"]
    if tok.get("refresh_token"):
        state["refresh_token"] = tok["refresh_token"]
    state["expires_at"] = time.time() + float(tok.get("expires_in", 3600))


def refresh(state):
    if not state.get("refresh_token"):
        raise Fail("signed out; run login")
    status, _, body = request(
        state["token_endpoint"],
        {
            "grant_type": "refresh_token",
            "refresh_token": state["refresh_token"],
            "client_id": state["client_id"],
            "resource": MCP_URL,
        },
        form=True,
    )
    if status != 200:
        state.pop("refresh_token", None)
        state.pop("access_token", None)
        save_state(state)
        raise Fail("session expired; run login")
    store_tokens(state, json.loads(body))
    save_state(state)


def access_token(state):
    if not state.get("access_token"):
        raise Fail("signed out; run login")
    if state.get("expires_at", 0) - 60 < time.time():
        refresh(state)
    return state["access_token"]


# --- mcp -------------------------------------------------------------------


def parse_rpc(headers, body, want_id):
    ctype = (headers.get("Content-Type") or "").split(";")[0].strip()
    if ctype == "text/event-stream":
        data = []
        for line in body.decode().splitlines() + [""]:
            if line.startswith("data:"):
                data.append(line[5:].lstrip())
            elif not line and data:
                msg = json.loads("\n".join(data))
                data = []
                if msg.get("id") == want_id:
                    return msg
        raise Fail("no response in event stream")
    return json.loads(body)


class Mcp:
    def __init__(self, state):
        self.state = state
        self.next_id = 1

    def post(self, payload, timeout=30):
        headers = {
            "Accept": "application/json, text/event-stream",
            "Authorization": "Bearer " + access_token(self.state),
            "MCP-Protocol-Version": PROTOCOL_VERSION,
        }
        if self.state.get("session_id"):
            headers["Mcp-Session-Id"] = self.state["session_id"]
        return request(MCP_URL, payload, headers, timeout=timeout)

    def rpc(self, method, params, timeout=30, retried=False):
        rid = self.next_id
        self.next_id += 1
        status, headers, body = self.post(
            {"jsonrpc": "2.0", "id": rid, "method": method, "params": params}, timeout
        )
        if status == 401 and not retried:
            refresh(self.state)
            return self.rpc(method, params, timeout, True)
        if status == 404 and self.state.get("session_id") and not retried:
            self.state.pop("session_id")
            self.initialize()
            return self.rpc(method, params, timeout, True)
        if status >= 400:
            raise Fail(f"{method} -> HTTP {status}: {body[:200].decode(errors='replace')}")
        msg = parse_rpc(headers, body, rid)
        if "error" in msg:
            raise Fail(f"{method}: {msg['error'].get('message')}")
        if method == "initialize":
            self.state["session_id"] = headers.get("Mcp-Session-Id") or ""
        return msg["result"]

    def initialize(self):
        self.rpc(
            "initialize",
            {
                "protocolVersion": PROTOCOL_VERSION,
                "capabilities": {},
                "clientInfo": {"name": "puck-dms", "version": "0.1.0"},
            },
        )
        self.post({"jsonrpc": "2.0", "method": "notifications/initialized"})
        save_state(self.state)

    def puck(self, action, params):
        if "session_id" not in self.state:
            self.initialize()
        args = {"action": action, "params": params}
        result = self.rpc("tools/call", {"name": "puck", "arguments": args}, TIMEOUT)
        out = result.get("structuredContent")
        if result.get("isError") or not out:
            text = " ".join(c.get("text", "") for c in result.get("content", []))
            raise Fail(text.strip() or "puck failed")
        return out


def send(text, new):
    state = load_state()
    mcp = Mcp(state)
    params = {"message": text}
    if new or not state.get("conversation_id"):
        params["newConversation"] = True
    else:
        params["conversationID"] = state["conversation_id"]
    out = mcp.puck("send", params)
    deadline = time.monotonic() + TIMEOUT
    while out["status"] in ("queued", "working"):
        if time.monotonic() > deadline:
            raise Fail("Puck is still working; ask again later")
        time.sleep(3)
        out = mcp.puck("read_reply", {"replyHandle": out["replyHandle"]})
    conv = state["conversation_id"] = out["conversationID"]
    older = [c for c in state.get("conversations", []) if c != conv]
    state["conversations"] = (older + [conv])[-20:]
    save_state(state)
    if out["status"] == "failed":
        raise Fail(out.get("error") or "Puck failed")
    reply = out.get("reply") or ""
    if out["status"] == "waiting_for_user":
        q = out.get("question") or {}
        reply = "\n\n".join(filter(None, [q.get("title"), q.get("message"), out["url"]]))
    emit(reply=reply, conversation=out["conversationID"], status=out["status"])


# --- threads api -----------------------------------------------------------


# NOTE: cache the token; commands such as `op read` prompt on every run.
def api_token(tstate, fresh=False):
    if tstate.get("token") and tstate.get("token_command") == TOKEN_COMMAND and not fresh:
        return tstate["token"]
    if not TOKEN_COMMAND:
        raise Fail("no Threads API token command; see the Puck README")
    token = subprocess.run(
        ["sh", "-c", TOKEN_COMMAND], capture_output=True, text=True, timeout=120
    ).stdout.strip()
    if not token:
        raise Fail("the Threads API token command printed nothing")
    tstate.update(token=token, token_command=TOKEN_COMMAND)
    save_state(tstate, THREADS_PATH)
    return token


def api(tstate, path, data=None):
    for fresh in (False, True):
        headers = {
            "Authorization": "Bearer " + api_token(tstate, fresh),
            "Accept": "application/json",
        }
        status, _, body = request(API_URL + path, data, headers)
        if status != 401:
            break
    if status >= 400:
        try:
            out = json.loads(body)
            detail = out.get("error") or out.get("message")
        except ValueError:
            detail = body[:200].decode(errors="replace")
        raise Fail(f"Threads API {status}: {detail}")
    return json.loads(body)


def last_reply(tstate, thread):
    text, cursor = "", ""
    while True:
        page = api(tstate, f"/threads/{thread}/messages?limit=100{cursor}")
        for m in page["messages"]:
            parts = [c["text"] for c in m.get("content", []) if c.get("type") == "text"]
            if m.get("role") == "assistant" and parts:
                text = "\n\n".join(parts).strip()
        if not page.get("nextCursor"):
            return text
        cursor = "&cursor=" + urllib.parse.quote(page["nextCursor"])


def threads():
    state = load_state()
    tstate = load_state(THREADS_PATH)
    parents = set(state.get("conversations", []))
    seen = tstate.get("seen")
    first = seen is None
    seen = seen or {}
    rows = []
    for t in api(tstate, "/user/threads?limit=100")["threads"]:
        if t.get("parentThreadID") not in parents:
            continue
        row = {
            "id": t["id"],
            "title": t.get("title") or "",
            "state": (t.get("agentState") or {}).get("state", "starting"),
            "url": f"{ORIGIN}/threads/{t['id']}",
        }
        mark = f"{row['state']}:{t.get('stats', {}).get('messageCount')}"
        if not first and row["state"] in SETTLED and seen.get(t["id"]) != mark:
            row["lastMessage"] = last_reply(tstate, t["id"])
        seen[t["id"]] = mark
        rows.append(row)
    tstate["seen"] = {r["id"]: seen[r["id"]] for r in rows}
    save_state(tstate, THREADS_PATH)
    emit(threads=rows)


def reply(thread, text, steer):
    body = {"message": text}
    if steer:
        body["steer"] = True
    out = api(load_state(THREADS_PATH), f"/threads/{thread}/messages", body)
    emit(messageID=out["messageID"], url=out["thread"]["url"])


# --- main ------------------------------------------------------------------


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd", required=True)
    lp = sub.add_parser("login")
    lp.add_argument("--no-browser", action="store_true")
    sub.add_parser("status")
    sub.add_parser("logout")
    sp = sub.add_parser("send")
    sp.add_argument("--new", action="store_true")
    sp.add_argument("text")
    sub.add_parser("threads")
    rp = sub.add_parser("reply")
    rp.add_argument("--steer", action="store_true")
    rp.add_argument("thread")
    rp.add_argument("text")
    args = p.parse_args()

    try:
        if args.cmd == "login":
            login(not args.no_browser)
        elif args.cmd == "status":
            state = load_state()
            emit(signedIn=bool(state.get("refresh_token") or state.get("access_token")), mcp=MCP_URL, clientId=CLIENT_ID)
        elif args.cmd == "logout":
            for path in (STATE_PATH, THREADS_PATH):
                if os.path.exists(path):
                    os.remove(path)
            emit(signedIn=False)
        elif args.cmd == "send":
            text = sys.stdin.read() if args.text == "-" else args.text
            if not text.strip():
                raise Fail("empty message")
            send(text.strip(), args.new)
        elif args.cmd == "threads":
            threads()
        elif args.cmd == "reply":
            text = sys.stdin.read() if args.text == "-" else args.text
            if not text.strip():
                raise Fail("empty message")
            reply(args.thread, text.strip(), args.steer)
    except Fail as e:
        emit(error=str(e))
        sys.exit(1)
    except KeyboardInterrupt:
        emit(error="interrupted")
        sys.exit(130)


if __name__ == "__main__":
    main()
