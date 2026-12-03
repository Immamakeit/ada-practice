from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import mimetypes

PREVIEW_DIR = Path(__file__).resolve().parent
PAGE = PREVIEW_DIR / "index.html"
RADAR_PAGE = PREVIEW_DIR / "radar.html"
RADAR_ASSETS = {
    "/radar.css": PREVIEW_DIR / "radar.css",
    "/radar.js": PREVIEW_DIR / "radar.js",
}
OUTPUT = Path("/build/preview.log")


class PreviewHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/":
            content_type, data = "text/html", PAGE.read_bytes()
        elif self.path in ("/radar", "/radar/"):
            content_type, data = "text/html", RADAR_PAGE.read_bytes()
        elif self.path in RADAR_ASSETS:
            asset = RADAR_ASSETS[self.path]
            content_type, data = mimetypes.guess_type(asset.name)[0] or "application/octet-stream", asset.read_bytes()
        elif self.path == "/version":
            assets = [PAGE, RADAR_PAGE, *RADAR_ASSETS.values()]
            version = ",".join(
                f"{asset.stat().st_mtime_ns}:{asset.stat().st_size}"
                for asset in assets
                if asset.exists()
            )
            content_type, data = "text/plain", version.encode("ascii")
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
