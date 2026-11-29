"""Minimal request-shape bridge: forwards to api.kimi.com/coding/v1/chat/completions,
rewriting temperature to 1 (the only value that endpoint accepts). Loopback only."""
import json
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.request import Request, urlopen

UPSTREAM = "https://api.kimi.com/coding/v1/chat/completions"


class Handler(BaseHTTPRequestHandler):
    def do_POST(self):
        length = int(self.headers.get("Content-Length", 0))
        payload = json.loads(self.rfile.read(length) or b"{}")
        payload["temperature"] = 1
        req = Request(UPSTREAM, json.dumps(payload).encode(), {
            "Content-Type": "application/json",
            "Authorization": self.headers.get("Authorization", ""),
        }, method="POST")
        try:
            with urlopen(req, timeout=120) as resp:
                body = resp.read()
                self.send_response(resp.status)
        except Exception as exc:  # surface upstream error bodies verbatim
            body = getattr(exc, "read", lambda: json.dumps({"error": str(exc)}).encode())()
            self.send_response(getattr(exc, "code", 500))
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


HTTPServer(("127.0.0.1", 8765), Handler).serve_forever()
