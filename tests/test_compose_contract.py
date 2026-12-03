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

    def test_local_mailpit_has_project_named_persistent_storage(self):
        mailpit = self.services["mailpit"]
        self.assertEqual(mailpit["image"], "axllent/mailpit:v1.27.4")
        self.assertEqual(
            self.configuration["volumes"]["mailpit_data"]["name"],
            "ada-practice-mailpit-data",
        )
        self.assertTrue(
            any(
                port["host_ip"] == "127.0.0.1"
                and port["target"] == 8025
                and port["published"] == "8025"
                for port in mailpit["ports"]
            )
        )


if __name__ == "__main__":
    unittest.main()
