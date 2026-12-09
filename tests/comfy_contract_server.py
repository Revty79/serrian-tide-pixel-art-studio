"""Scripted local HTTP counterpart for the ComfyUI connector contract test."""

from argparse import ArgumentParser
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
import json


class ContractServer(BaseHTTPRequestHandler):
    def send_bytes(self, body, content_type="application/json", status=200):
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def send_json(self, body, status=200):
        self.send_bytes(json.dumps(body).encode(), status=status)

    def do_GET(self):
        if self.path == "/system_stats":
            self.send_json({"system": {"os": "isolated-contract-test"}})
        elif self.path == "/history/test-job-1":
            self.send_json({"test-job-1": {"outputs": {"2": {"images": [
                {"filename": "fixture.png", "subfolder": "", "type": "output"}
            ]}}}})
        elif self.path == "/history/test-job-2":
            self.send_json({})
        elif self.path == "/view?filename=fixture.png&subfolder=&type=output":
            self.send_bytes(self.server.fixture, "image/png")
        else:
            self.send_json({}, 404)

    def do_POST(self):
        count = int(self.headers.get("Content-Length", "0"))
        if not 0 < count < 1048576:
            self.send_json({}, 400)
            return
        payload = json.loads(self.rfile.read(count))
        if self.path == "/prompt":
            if not payload["prompt"]["1"]["inputs"]["text"] or payload["prompt"]["2"]["inputs"]["filename_prefix"] != "pixel-studio":
                self.send_json({"error": "unexpected prompt"}, 400)
                return
            self.server.jobs += 1
            self.send_json({"prompt_id": f"test-job-{self.server.jobs}"})
        elif self.path == "/queue" and payload == {"delete": ["test-job-2"]}:
            self.send_json({"deleted": True})
        else:
            self.send_json({}, 404)


if __name__ == "__main__":
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=0)
    parser.add_argument("--fixture", type=Path, required=True)
    parser.add_argument("--ready", type=Path, required=True)
    args = parser.parse_args()
    with HTTPServer(("127.0.0.1", args.port), ContractServer) as server:
        server.fixture = args.fixture.read_bytes()
        server.jobs = 0
        args.ready.write_text(f"http://127.0.0.1:{server.server_port}", encoding="utf8")
        server.serve_forever()
