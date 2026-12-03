import os
import subprocess
import tempfile
import unittest
from pathlib import Path


PROJECT_ROOT = Path(__file__).resolve().parents[1]


class ResetConfirmationTests(unittest.TestCase):
    def test_reset_confirmation_names_all_project_volumes(self):
        with tempfile.TemporaryDirectory() as temporary:
            bin_dir = Path(temporary) / "bin"
            bin_dir.mkdir()
            docker = bin_dir / "docker"
            docker.write_text("#!/usr/bin/env bash\nexit 0\n", encoding="utf-8")
            docker.chmod(0o755)
            environment = os.environ.copy()
            environment["PATH"] = f"{bin_dir}:{environment['PATH']}"

            result = subprocess.run(
                [str(PROJECT_ROOT / "dev.sh"), "reset"],
                cwd=PROJECT_ROOT,
                input="n\n",
                capture_output=True,
                text=True,
                env=environment,
                check=True,
            )

            self.assertIn("ada-practice-build", result.stdout)
            self.assertIn("ada-practice-postgres-data", result.stdout)
            self.assertIn("ada-practice-mailpit-data", result.stdout)
            self.assertIn("초기화를 취소했습니다", result.stdout)


if __name__ == "__main__":
    unittest.main()
