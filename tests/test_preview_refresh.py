import importlib.util
import os
import threading
import time
import unittest
import urllib.request
from pathlib import Path
from http.server import ThreadingHTTPServer
from tempfile import TemporaryDirectory


PROJECT_ROOT = Path(__file__).resolve().parents[1]
PREVIEW_DIR = PROJECT_ROOT / "scripts" / "local" / "preview"
SERVER_FILE = PREVIEW_DIR / "server.py"

spec = importlib.util.spec_from_file_location("preview_server", SERVER_FILE)
preview_server = importlib.util.module_from_spec(spec)
spec.loader.exec_module(preview_server)


class PreviewRefreshTests(unittest.TestCase):
    def test_page_version_changes_and_updated_page_is_served(self):
        with TemporaryDirectory() as temporary:
            page = Path(temporary) / "index.html"
            page.write_text("<h1>초기 화면</h1>", encoding="utf-8")
            preview_server.PAGE = page
            server = ThreadingHTTPServer(("127.0.0.1", 0), preview_server.PreviewHandler)
            worker = threading.Thread(target=server.serve_forever, daemon=True)
            worker.start()
            address = f"http://127.0.0.1:{server.server_port}"
            try:
                with urllib.request.urlopen(f"{address}/version") as response:
                    first_version = response.read().decode("ascii")

                page.write_text("<h1>변경된 화면</h1>", encoding="utf-8")
                os.utime(page, ns=(time.time_ns(), time.time_ns()))
                with urllib.request.urlopen(f"{address}/version") as response:
                    second_version = response.read().decode("ascii")
                with urllib.request.urlopen(address) as response:
                    content = response.read().decode("utf-8")

                self.assertNotEqual(first_version, second_version)
                self.assertIn("변경된 화면", content)
            finally:
                server.shutdown()
                server.server_close()
                worker.join(timeout=2)

    def test_radar_console_route_and_assets_are_served(self):
        server = ThreadingHTTPServer(("127.0.0.1", 0), preview_server.PreviewHandler)
        worker = threading.Thread(target=server.serve_forever, daemon=True)
        worker.start()
        address = f"http://127.0.0.1:{server.server_port}"
        try:
            with urllib.request.urlopen(f"{address}/radar") as response:
                page = response.read().decode("utf-8")
            with urllib.request.urlopen(f"{address}/radar.css") as response:
                style = response.read().decode("utf-8")
            with urllib.request.urlopen(f"{address}/radar.js") as response:
                script = response.read().decode("utf-8")

            self.assertIn("레이더 관제", page)
            self.assertIn("/radar.css", page)
            self.assertIn("/radar.js", page)
            self.assertIn("시안 데이터", page)
            self.assertIn("prefers-reduced-motion", style)
            self.assertIn("addEventListener", script)
            self.assertIn("항공기 선택", script)
        finally:
            server.shutdown()
            server.server_close()
            worker.join(timeout=2)

    def test_browser_polls_page_version_and_reloads_on_change(self):
        page = (PREVIEW_DIR / "index.html").read_text(encoding="utf-8")
        self.assertIn("fetch('/version'", page)
        self.assertIn("location.reload()", page)


if __name__ == "__main__":
    unittest.main()
