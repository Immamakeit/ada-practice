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

    def test_retention_cleanup_combines_age_and_logical_size_and_only_deletes_tracks(self):
        store_spec = PROJECT_ROOT / "src/radar-retention-store.ads"
        store_body = PROJECT_ROOT / "src/radar-retention-store.adb"
        self.assertTrue(store_spec.exists())
        self.assertTrue(store_body.exists())

        spec = store_spec.read_text(encoding="utf-8")
        body = store_body.read_text(encoding="utf-8")
        self.assertIn("function Cleanup", spec)
        self.assertIn("max_age_days", body)
        self.assertIn("max_storage_bytes", body)
        self.assertIn("pg_column_size", body)
        self.assertIn("collected_at", body)
        self.assertIn("radar_track_observation", body)
        self.assertNotIn("DELETE FROM awa_user", body)
        self.assertNotIn("DELETE FROM radar_user_settings", body)

    def test_background_cleanup_worker_is_started_with_the_web_server(self):
        main = (PROJECT_ROOT / "src/ada_practice.adb").read_text(encoding="utf-8")
        script = (PROJECT_ROOT / "scripts/local/ada-dev").read_text(
            encoding="utf-8"
        )
        self.assertIn("Retention_Worker", main)
        self.assertIn("Radar.Retention.Store.Cleanup", main)
        self.assertIn("Retention_Worker.Start", main)
        self.assertIn('Value ("RADAR_RETENTION_WORKER")', main)
        self.assertIn("RADAR_RETENTION_WORKER=1", script)

    def test_retention_run_result_is_persisted_and_shown_to_admin(self):
        migration = (
            PROJECT_ROOT
            / "db/migrate/radar_practice/6/001-postgresql-retention-run.sql"
        ).read_text(encoding="utf-8")
        store = (PROJECT_ROOT / "src/radar-retention-store.ads").read_text(
            encoding="utf-8"
        )
        servlet = (PROJECT_ROOT / "src/radar-retention-servlets.adb").read_text(
            encoding="utf-8"
        )
        main = (PROJECT_ROOT / "src/ada_practice.adb").read_text(
            encoding="utf-8"
        )

        self.assertIn("radar_retention_run", migration)
        self.assertIn("procedure Record_Run", store)
        self.assertIn("function Last_Run", store)
        self.assertIn("Radar.Retention.Store.Record_Run", main)
        self.assertIn("최근 정리 결과", servlet)
        self.assertIn("Logical_Usage", servlet)
        self.assertIn('Action = "run"', servlet)


if __name__ == "__main__":
    unittest.main()
