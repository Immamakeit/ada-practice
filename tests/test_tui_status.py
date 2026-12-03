import os
import pty
import select
import subprocess
import tempfile
import time
import unittest
from pathlib import Path


PROJECT_ROOT = Path(__file__).resolve().parents[1]


class TuiStatusTests(unittest.TestCase):
    def test_menu_shows_ada_web_and_database_service_states(self):
        with tempfile.TemporaryDirectory() as temporary:
            bin_dir = Path(temporary) / "bin"
            bin_dir.mkdir()
            docker = bin_dir / "docker"
            docker.write_text(
                "#!/usr/bin/env bash\n"
                "if [[ $1 == compose && $2 == version ]]; then exit 0; fi\n"
                "if [[ $1 == compose ]] && [[ \" $* \" == *' ps '* ]]; then\n"
                "  printf 'db running healthy\\nada running \\npreview running healthy\\n'\n"
                "  exit 0\n"
                "fi\n"
                "exit 0\n",
                encoding="utf-8",
            )
            docker.chmod(0o755)

            master, slave = pty.openpty()
            environment = os.environ.copy()
            environment["PATH"] = f"{bin_dir}:{environment['PATH']}"
            environment["TERM"] = "xterm"
            process = subprocess.Popen(
                [str(PROJECT_ROOT / "dev.sh")],
                cwd=PROJECT_ROOT,
                stdin=slave,
                stdout=slave,
                stderr=slave,
                env=environment,
                close_fds=True,
            )
            os.close(slave)
            output = bytearray()
            deadline = time.monotonic() + 5
            try:
                while time.monotonic() < deadline:
                    readable, _, _ = select.select([master], [], [], 0.1)
                    if readable:
                        chunk = os.read(master, 65536)
                        if chunk:
                            output.extend(chunk)
                    text = output.decode("utf-8", errors="replace")
                    if "Q 닫기" in text:
                        os.write(master, b"q")
                        break
                process.wait(timeout=3)
            finally:
                if process.poll() is None:
                    process.kill()
                    process.wait()
                os.close(master)

            text = output.decode("utf-8", errors="replace")
            self.assertIn("Ada  가동 중", text)
            self.assertIn("웹  가동 중", text)
            self.assertIn("DB  가동 중", text)


if __name__ == "__main__":
    unittest.main()
