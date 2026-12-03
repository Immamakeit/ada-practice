import unittest
from pathlib import Path


PROJECT_ROOT = Path(__file__).resolve().parents[1]


class AccountsIntegrationContractTests(unittest.TestCase):
    def test_awa_user_module_is_registered_and_public_registration_is_disabled(self):
        applications = (PROJECT_ROOT / "src/radar-web-applications.adb").read_text(
            encoding="utf-8"
        )
        script = (PROJECT_ROOT / "scripts/local/ada-dev").read_text(
            encoding="utf-8"
        )

        self.assertIn("AWA.Users.Modules.NAME", applications)
        self.assertIn("Register", applications)
        self.assertIn("app_login_register=false", script)
        self.assertIn("radar.config=/workspace/config/radar.properties", script)
        self.assertIn("awa/db/migrate", script)

    def test_awa_cli_user_and_migration_commands_are_available(self):
        server = (PROJECT_ROOT / "src/ada_practice.adb").read_text(encoding="utf-8")

        self.assertIn("AWA.Commands.User", server)
        self.assertIn("AWA.Commands.Migrate", server)
        self.assertIn("User_Command", server)

    def test_user_cli_uses_the_same_pinned_application_and_configuration(self):
        script = (PROJECT_ROOT / "scripts/local/ada-dev").read_text(
            encoding="utf-8"
        )
        dev = (PROJECT_ROOT / "dev.sh").read_text(encoding="utf-8")

        self.assertIn("user)", script)
        self.assertIn("user)", dev)
        self.assertIn("-c /workspace/config/ada-practice.properties user", script)

    def test_application_migration_directory_is_versioned(self):
        self.assertTrue((PROJECT_ROOT / "db/migrate/.gitkeep").is_file())

    def test_fresh_database_bootstraps_ado_and_awa_postgresql_schemas(self):
        dockerfile = (PROJECT_ROOT / "scripts/local/Dockerfile").read_text(
            encoding="utf-8"
        )
        bootstrap = (PROJECT_ROOT / "scripts/local/bootstrap-db").read_text(
            encoding="utf-8"
        )
        script = (PROJECT_ROOT / "scripts/local/ada-dev").read_text(
            encoding="utf-8"
        )

        self.assertIn("postgresql-client", dockerfile)
        self.assertIn("ado_sequence", bootstrap)
        self.assertIn("awa_user", bootstrap)
        self.assertIn("bootstrap-db", script)


if __name__ == "__main__":
    unittest.main()
