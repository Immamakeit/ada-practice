import unittest
from pathlib import Path


PROJECT_ROOT = Path(__file__).resolve().parents[1]


class TrackStorageContractTests(unittest.TestCase):
    def test_observation_schema_keeps_source_and_collection_times_separate(self):
        migration = (
            PROJECT_ROOT
            / "db/migrate/radar_practice/4/001-postgresql-track-observations.sql"
        ).read_text(encoding="utf-8")

        self.assertIn("radar_track_observation", migration)
        self.assertIn("observed_at", migration)
        self.assertIn("collected_at", migration)
        self.assertIn("UNIQUE (icao24, last_contact_at)", migration)

    def test_ada_store_validates_locations_and_persists_observations(self):
        store = (PROJECT_ROOT / "src/radar-observations-store.adb").read_text(
            encoding="utf-8"
        )

        self.assertIn("Is_Valid_Observation", store)
        self.assertIn("latitude", store)
        self.assertIn("longitude", store)
        self.assertIn("collected_at", store)
        self.assertIn("INSERT INTO radar_track_observation", store)

    def test_replay_store_filters_by_aircraft_and_period_in_time_order(self):
        store_spec = (PROJECT_ROOT / "src/radar-observations-store.ads").read_text(
            encoding="utf-8"
        )
        store_body = (PROJECT_ROOT / "src/radar-observations-store.adb").read_text(
            encoding="utf-8"
        )

        self.assertIn("function Search", store_spec)
        self.assertIn("From_Time", store_spec)
        self.assertIn("Until_Time", store_spec)
        self.assertIn("ORDER BY observed_at, collected_at", store_body)
        self.assertIn("icao24 = ?", store_body)

    def test_opensky_state_vector_parser_handles_null_positions_and_timestamps(self):
        parser_spec = PROJECT_ROOT / "src/radar-opensky.ads"
        parser_body = PROJECT_ROOT / "src/radar-opensky.adb"

        self.assertTrue(parser_spec.exists())
        self.assertTrue(parser_body.exists())
        body = parser_body.read_text(encoding="utf-8")
        self.assertIn("states", body)
        self.assertIn("Is_Valid_Observation", body)
        self.assertIn("Observed_At", body)
        self.assertIn("Collected_At", body)

    def test_replay_controller_supports_deterministic_playback_controls(self):
        replay_spec = PROJECT_ROOT / "src/radar-replay.ads"
        replay_body = PROJECT_ROOT / "src/radar-replay.adb"

        self.assertTrue(replay_spec.exists())
        self.assertTrue(replay_body.exists())
        spec = replay_spec.read_text(encoding="utf-8")
        body = replay_body.read_text(encoding="utf-8")
        for operation in ("Play", "Pause", "Seek", "Set_Speed", "Tick"):
            self.assertIn(f"procedure {operation}", spec)
            self.assertIn(f"end {operation};", body)

    def test_map_data_api_is_registered_and_requires_authenticated_context(self):
        applications = (PROJECT_ROOT / "src/radar-web-applications.adb").read_text(
            encoding="utf-8"
        )
        applications_spec = (PROJECT_ROOT / "src/radar-web-applications.ads").read_text(
            encoding="utf-8"
        )
        self.assertIn('Name => "observations"', applications)
        self.assertIn("Radar.Map.Servlets", applications_spec)

        servlet_spec = PROJECT_ROOT / "src/radar-map-servlets.ads"
        servlet_body = PROJECT_ROOT / "src/radar-map-servlets.adb"
        self.assertTrue(servlet_spec.exists())
        self.assertTrue(servlet_body.exists())
        body = servlet_body.read_text(encoding="utf-8")
        self.assertIn("if Context = null", body)
        self.assertIn("Latest_In_Area", body)
        self.assertIn('application/json', body)
        script = (PROJECT_ROOT / "scripts/local/ada-dev").read_text(
            encoding="utf-8"
        )
        self.assertIn('<url-pattern>/observations</url-pattern>', script)
        self.assertIn('<servlet-name>observations</servlet-name>', script)

    def test_latest_track_query_is_area_bounded_and_one_record_per_aircraft(self):
        store_spec = (PROJECT_ROOT / "src/radar-observations-store.ads").read_text(
            encoding="utf-8"
        )
        store_body = (PROJECT_ROOT / "src/radar-observations-store.adb").read_text(
            encoding="utf-8"
        )
        self.assertIn("Latest_In_Area", store_spec)
        self.assertIn("DISTINCT ON (icao24)", store_body)
        self.assertIn("latitude BETWEEN ? AND ?", store_body)
        self.assertIn("longitude BETWEEN ? AND ?", store_body)

    def test_replay_data_api_is_registered_and_uses_stored_time_range_search(self):
        applications = (PROJECT_ROOT / "src/radar-web-applications.adb").read_text(
            encoding="utf-8"
        )
        applications_spec = (PROJECT_ROOT / "src/radar-web-applications.ads").read_text(
            encoding="utf-8"
        )
        self.assertIn('Name => "replay"', applications)
        self.assertIn("Radar.Replay.Servlets", applications_spec)

        servlet_spec = PROJECT_ROOT / "src/radar-replay-servlets.ads"
        servlet_body = PROJECT_ROOT / "src/radar-replay-servlets.adb"
        self.assertTrue(servlet_spec.exists())
        self.assertTrue(servlet_body.exists())
        body = servlet_body.read_text(encoding="utf-8")
        self.assertIn("Request.Get_Parameter (\"icao24\")", body)
        self.assertIn("Request.Get_Parameter (\"from\")", body)
        self.assertIn("Request.Get_Parameter (\"until\")", body)
        self.assertIn("Radar.Observations.Store.Search", body)
        script = (PROJECT_ROOT / "scripts/local/ada-dev").read_text(
            encoding="utf-8"
        )
        self.assertIn('<url-pattern>/replay</url-pattern>', script)


if __name__ == "__main__":
    unittest.main()
