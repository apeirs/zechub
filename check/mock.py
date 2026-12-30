"""Stand-in for a node's local RPC port. It only answers fixed replies on 127.0.0.1. No node, no network, no coins.

usage: mock.py COOKIE_FILE LOG_FILE
Port 8232: JSON-RPC. The password is made up at each start and written to COOKIE_FILE as "__cookie__:<44 characters>".
Port 8299: /rotate writes a new password (like a restart), /finality/before and /finality/after pick a reply, /quit ends.
"""
import base64, hashlib, json, os, socketserver, sys, threading, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

HERE = os.path.dirname(os.path.abspath(__file__))
REPLIES = json.load(open(os.path.join(HERE, "replies.json"), encoding="utf-8"))
COOKIE, LOG = sys.argv[1], sys.argv[2]
S = {"n": 0, "finality": "after", "faucet": set()}
PARAMS = {"getblockcount": 0, "wallet_spendable_funds": 0, "wallet_staking_positions": 0, "get_tfl_recency_status": 0,
          "requestfaucetdonation": 1, "wallet_staking_action": 1}


def new_cookie():
    S["n"] += 1
    word = "made-up test password %d" % S["n"]
    S["cookie"] = "__cookie__:" + base64.b64encode(hashlib.sha256(word.encode()).digest()).decode()
    os.makedirs(os.path.dirname(COOKIE), exist_ok=True)
    with open(COOKIE, "w", newline="") as f:
        f.write(S["cookie"])


def check(req):
    """Returns the problems of a request body, as a strict server would see them."""
    bad = []
    if not isinstance(req, dict):
        return ["not an object"]
    if req.get("jsonrpc") != "2.0":
        bad.append("jsonrpc")
    if type(req.get("id")) is not int:
        bad.append("id type")
    m, p = req.get("method"), req.get("params")
    if type(m) is not str:
        bad.append("method type")
    if type(p) is not list:
        return bad + ["params type"]
    if m in PARAMS and len(p) != PARAMS[m]:
        bad.append("number of params")
    elif m == "requestfaucetdonation" and not (type(p[0]) is dict and list(p[0]) == ["address"] and type(p[0]["address"]) is str):
        bad.append("faucet params")
    elif m == "wallet_staking_action":
        a = p[0].get("CreateNewDelegationBond") if type(p[0]) is dict else None
        if not (type(a) is dict and type(a.get("amount_zats")) is int and str(a.get("target_finalizer")).startswith("zfinv1")):
            bad.append("stake params")
    return bad


class Rpc(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    server_version, sys_version = "mock", ""

    def log_message(self, *a):
        pass

    def send(self, status, obj, extra=()):
        b = json.dumps(obj, separators=(",", ":")).encode()
        self.send_response(status)
        self.send_header("content-type", "application/json; charset=utf-8" if status == 200 else "application/json")
        for k, v in extra:
            self.send_header(k, v)
        self.send_header("content-length", str(len(b)))
        self.end_headers()
        self.wfile.write(b)

    def do_POST(self):
        t = time.time()
        raw = self.rfile.read(int(self.headers.get("content-length") or 0))
        auth = self.headers.get_all("authorization") or []
        want = "Basic " + base64.b64encode(S["cookie"].encode()).decode()
        ok = auth == [want]
        rec = {"auth": "right" if ok else ("none" if not auth else "wrong"), "auth_headers": len(auth),
               "type": self.headers.get("content-type"), "expect": self.headers.get("expect"),
               "agent": (self.headers.get("user-agent") or "")[:90]}
        try:
            req = json.loads(raw.decode("utf-8"))
            rec["method"], rec["problems"] = req.get("method"), check(req)
        except ValueError as e:
            req = None
            rec["problems"] = ["invalid JSON: %s" % e]
        try:
            if not ok:
                self.send(401, {"jsonrpc": "2.0", "error": {"code": 401, "message": "unauthenticated method"}, "id": None},
                          [("www-authenticate", 'Basic realm="jsonrpc"')])
            elif req is None or rec["problems"]:
                self.send(200, {"jsonrpc": "2.0", "id": 1, "error": {"code": -32602, "message": "Invalid params"}})
            else:
                self.answer(req)
        except OSError as e:
            rec["client_gone"] = type(e).__name__
        rec["seconds"] = round(time.time() - t, 1)
        with open(LOG, "a") as f:
            f.write(json.dumps(rec) + "\n")

    def answer(self, req):
        m = req["method"]
        if m == "get_tfl_recency_status" and S["finality"] == "before":
            m += ".before"
        if m == "requestfaucetdonation":
            a = req["params"][0]["address"]
            if a in S["faucet"]:
                return self.send(200, {"jsonrpc": "2.0", "id": 1, "error": {"code": -1, "message": "still pending, come back later"}})
            S["faucet"].add(a)
        if m == "wallet_staking_action":
            wait = float(os.environ.get("STAKE_WAIT", "250"))
            time.sleep(wait)
            return self.send(200, {"jsonrpc": "2.0", "id": 1, "error": {"code": -1, "message": "staking action outside staking window"}})
        self.send(200, REPLIES.get(m, REPLIES["unknown"]))


class Control(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def do_GET(self):
        p = self.path.strip("/").split("/")
        if p[0] == "rotate":
            new_cookie()
        elif p[0] == "finality":
            S["finality"] = p[1]
        b = json.dumps({"path": self.path, "password_sent_here_too": bool(self.headers.get("authorization"))}).encode()
        self.send_response(200)
        self.send_header("content-type", "application/json")
        self.send_header("content-length", str(len(b)))
        self.end_headers()
        self.wfile.write(b)
        if p[0] == "quit":
            os._exit(0)


class Server(ThreadingHTTPServer):
    def server_bind(self):  # without the slow host name lookup that HTTPServer does here on a Mac
        socketserver.TCPServer.server_bind(self)
        self.server_name, self.server_port = self.server_address[:2]


rpc = Server(("127.0.0.1", 8232), Rpc)
new_cookie()
threading.Thread(target=Server(("127.0.0.1", 8299), Control).serve_forever, daemon=True).start()
rpc.serve_forever()
