import unittest
from pathlib import Path


PROJECT_ROOT = Path(__file__).resolve().parents[1]


class RetentionConfigurationContractTests(unittest.TestCase):
    def test_retention_settings_are_persisted_as_one_shared_policy(self):
        migration = (
            PROJECT_ROOT
            / "db/migrate/radar_practice/5/001-postgresql-retention-settings.sql"
        ).read_text(encoding="utf-8")

        self.assertIn("CREATE TABLE radar_retention_config", migration)
        self.assertIn("max_age_days", migration)
        self.assertIn("max_storage_bytes", migration)
        self.assertIn("CHECK (id = 1)", migration)
        self.assertIn("CHECK (max_age_days > 0)", migration)
        self.assertIn("CHECK (max_storage_bytes > 0)", migration)

    def test_retention_settings_screen_is_admin_only_and_registered(self):
        application = (PROJECT_ROOT / "src/radar-web-applications.adb").read_text(
            encoding="utf-8"
        )
        application_spec = (
            PROJECT_ROOT / "src/radar-web-applications.ads"
        ).read_text(encoding="utf-8")
        script = (PROJECT_ROOT / "scripts/local/ada-dev").read_text(
            encoding="utf-8"
        )

        self.assertIn('Name => "retention-settings"', application)
        self.assertIn("Radar.Retention.Servlets", application_spec)
        self.assertIn("<url-pattern>/retention-settings</url-pattern>", script)

        servlet = PROJECT_ROOT / "src/radar-retention-servlets.adb"
        self.assertTrue(servlet.exists())
        body = servlet.read_text(encoding="utf-8")
        self.assertIn("role = 'admin'", body)
        self.assertIn("radar_retention_config", body)
        self.assertIn("CSRF_ATTRIBUTE", body)


if __name__ == "__main__":
    unittest.main()
