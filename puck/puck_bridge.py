#!/usr/bin/env python3
"""Talk to Puck through Amp's MCP server.

Every command prints JSON objects, one per line; the last line is the result.
Failures print {"error": "..."} and exit 1.

  puck_bridge.py login [--no-browser]   sign in via the browser (OAuth + PKCE)
  puck_bridge.py status                 {"signedIn": bool, ...}
  puck_bridge.py logout
  puck_bridge.py send [--new] TEXT      {"reply": "..."}; TEXT "-" reads stdin
  puck_bridge.py new                    start a new Puck conversation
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
PROTOCOL_VERSION = "2025-06-18"
TIMEOUT = float(os.environ.get("PUCK_TIMEOUT", "600"))


class Fail(Exception):
    pass


def emit(**obj):
    print(json.dumps(obj), flush=True)


# --- state -----------------------------------------------------------------


def load_state():
    try:
        with open(STATE_PATH) as f:
            return json.load(f)
    except FileNotFoundError:
        return {}


def save_state(state):
    os.makedirs(os.path.dirname(STATE_PATH), mode=0o700, exist_ok=True)
    tmp = STATE_PATH + ".tmp"
    fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w") as f:
        json.dump(state, f)
    os.replace(tmp, STATE_PATH)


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
        tools = {t["name"]: t for t in self.rpc("tools/list", {})["tools"]}
        if "puck" not in tools:
            raise Fail("the MCP server has no puck tool")
        self.state["puck_arg"] = message_arg(tools["puck"].get("inputSchema", {}))
        save_state(self.state)

    def ask(self, text):
        if "puck_arg" not in self.state:
            self.initialize()
        return self.call("puck", {self.state["puck_arg"]: text})

    def call(self, name, args):
        if "puck_arg" not in self.state:
            self.initialize()
        result = self.rpc("tools/call", {"name": name, "arguments": args}, TIMEOUT)
        text = "\n\n".join(
            c.get("text", "") for c in result.get("content", []) if c.get("type") == "text"
        ).strip()
        if result.get("isError"):
            raise Fail(text or f"{name} failed")
        return text, result.get("structuredContent")


def message_arg(schema):
    props = schema.get("properties", {})
    for name in schema.get("required", []) + list(props):
        if props.get(name, {}).get("type") == "string":
            return name
    return "message"


def send(text, new):
    state = load_state()
    mcp = Mcp(state)
    if new:
        mcp.call("new_puck_conversation", {})
    reply, structured = mcp.ask(text)
    save_state(state)
    emit(reply=reply, structured=structured)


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
    sub.add_parser("new")
    args = p.parse_args()

    try:
        if args.cmd == "login":
            login(not args.no_browser)
        elif args.cmd == "status":
            state = load_state()
            emit(signedIn=bool(state.get("refresh_token") or state.get("access_token")), mcp=MCP_URL, clientId=CLIENT_ID)
        elif args.cmd == "logout":
            if os.path.exists(STATE_PATH):
                os.remove(STATE_PATH)
            emit(signedIn=False)
        elif args.cmd == "send":
            text = sys.stdin.read() if args.text == "-" else args.text
            if not text.strip():
                raise Fail("empty message")
            send(text.strip(), args.new)
        elif args.cmd == "new":
            state = load_state()
            Mcp(state).call("new_puck_conversation", {})
            save_state(state)
            emit(newConversation=True)
    except Fail as e:
        emit(error=str(e))
        sys.exit(1)
    except KeyboardInterrupt:
        emit(error="interrupted")
        sys.exit(130)


if __name__ == "__main__":
    main()
