from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

PAGE = Path(__file__).with_name("index.html")
OUTPUT = Path("/build/preview.log")


class PreviewHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/":
            content_type, data = "text/html", PAGE.read_bytes()
        elif self.path == "/version":
            content_type, data = "text/plain", str(PAGE.stat().st_mtime_ns).encode("ascii")
        elif self.path == "/healthz":
            content_type, data = "text/plain", b"OK"
        elif self.path == "/output":
            content_type = "text/plain"
            try:
                data = OUTPUT.read_bytes()
            except FileNotFoundError:
                data = b""
        else:
            self.send_error(404)
            return

        self.send_response(200)
        self.send_header("Content-Type", f"{content_type}; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, format, *args):
        if self.path not in ("/output", "/healthz"):
            super().log_message(format, *args)


if __name__ == "__main__":
    ThreadingHTTPServer(("0.0.0.0", 5173), PreviewHandler).serve_forever()
