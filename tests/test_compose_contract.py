import json
import subprocess
import unittest
from pathlib import Path


PROJECT_ROOT = Path(__file__).resolve().parents[1]


class ComposeContractTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        result = subprocess.run(
            [
                "docker",
                "compose",
                "--project-name",
                "ada-practice",
                "--project-directory",
                str(PROJECT_ROOT),
                "--file",
                str(PROJECT_ROOT / "compose.yaml"),
                "config",
                "--format",
                "json",
            ],
            check=True,
            capture_output=True,
            text=True,
        )
        cls.configuration = json.loads(result.stdout)
        cls.services = cls.configuration["services"]

    def test_local_stack_contains_ada_web_and_database_services(self):
        self.assertIn("ada", self.services)
        self.assertIn("preview", self.services)
        self.assertIn("db", self.services)

    def test_database_uses_project_named_persistent_volume(self):
        database = self.services["db"]
        self.assertEqual(database["image"], "postgres:18.7-alpine")
        database_volume = next(
            mount
            for mount in database["volumes"]
            if mount["type"] == "volume"
        )
        self.assertEqual(database_volume["source"], "postgres_data")
        self.assertEqual(database_volume["target"], "/var/lib/postgresql")
        self.assertEqual(
            self.configuration["volumes"]["postgres_data"]["name"],
            "ada-practice-postgres-data",
        )

    def test_database_is_healthy_checked_and_not_published_to_host(self):
        database = self.services["db"]
        self.assertIn("healthcheck", database)
        self.assertNotIn("ports", database)


if __name__ == "__main__":
    unittest.main()
