"""Local bridge between the Penpot plugin and this repo for the Penpot store-screenshot flow.

GET  /texts.json              serves the per-language texts (output of mockup_texts.py)
GET  /store_rows.js           serves the plugin helpers next to this file (the plugin evals them)
POST /<locale>/<name>.png     saves an exported board under <raw_dir>/<locale>/<name>.png

Listens on 127.0.0.1 only, with permissive CORS so the Penpot tab can reach it.
Usage (from ios/): python3 -I scripts/store_screenshots/penpot/bridge.py <texts.json> <raw_dir> [port=8767]
"""
import http.server
import os
import re
import sys

NAME = re.compile(r"[A-Za-z0-9-]+/[0-9]{2}_[a-z-]+_[0-9]+\.png")


class Bridge(http.server.BaseHTTPRequestHandler):
    texts_path = ""
    raw_dir = ""

    def cors(self):
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        self.send_header("Access-Control-Allow-Headers", "*")
        self.send_header("Access-Control-Allow-Private-Network", "true")

    def reply(self, code, body=b"", content_type="text/plain"):
        self.send_response(code)
        self.cors()
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_OPTIONS(self):
        self.reply(204)

    def do_GET(self):
        files = {
            "/texts.json": (self.texts_path, "application/json; charset=utf-8"),
            "/store_rows.js": (os.path.join(os.path.dirname(os.path.abspath(__file__)), "store_rows.js"), "text/javascript; charset=utf-8"),
        }
        if self.path not in files:
            self.reply(404, b"only /texts.json and /store_rows.js")
            return
        path, content_type = files[self.path]
        with open(path, "rb") as f:
            self.reply(200, f.read(), content_type)

    def do_POST(self):
        name = self.path.lstrip("/")
        if not NAME.fullmatch(name):
            self.reply(400, f"bad name {name}".encode())
            return
        data = self.rfile.read(int(self.headers["Content-Length"]))
        if not data.startswith(b"\x89PNG"):
            self.reply(400, b"not a PNG")
            return
        path = os.path.join(self.raw_dir, name)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as f:
            f.write(data)
        print(f"saved {name} ({len(data)} bytes)", flush=True)
        self.reply(200, b"ok")

    def log_message(self, *args):
        pass


if __name__ == "__main__":
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    Bridge.texts_path = os.path.abspath(sys.argv[1])
    Bridge.raw_dir = os.path.abspath(sys.argv[2])
    port = int(sys.argv[3]) if len(sys.argv) > 3 else 8767
    print(f"bridge on http://127.0.0.1:{port}: texts {Bridge.texts_path}, exports → {Bridge.raw_dir}", flush=True)
    http.server.ThreadingHTTPServer(("127.0.0.1", port), Bridge).serve_forever()
