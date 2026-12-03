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
        self.assertIn("view.ext=.html", script)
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

    def test_build_lock_is_released_before_long_lived_web_and_cli_commands(self):
        script = (PROJECT_ROOT / "scripts/local/ada-dev").read_text(
            encoding="utf-8"
        )

        self.assertNotIn("exec 9>/build/.lock", script)
        self.assertIn("flock /build/.lock alr build", script)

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

    def test_account_migration_stores_user_roles_and_private_settings(self):
        migration = (
            PROJECT_ROOT
            / "db/migrate/radar_practice/1/001-postgresql-account-settings.sql"
        ).read_text(encoding="utf-8")

        self.assertIn("radar_user_role", migration)
        self.assertIn("radar_user_settings", migration)
        self.assertIn("REFERENCES awa_user(id)", migration)
        self.assertIn("jsonb", migration.lower())

    def test_cli_has_first_admin_and_recovery_commands(self):
        script = (PROJECT_ROOT / "scripts/local/ada-dev").read_text(
            encoding="utf-8"
        )
        dev = (PROJECT_ROOT / "dev.sh").read_text(encoding="utf-8")

        self.assertIn("admin)", script)
        self.assertIn("create|recover", script)
        self.assertIn("/auth/validate/", script)
        self.assertIn("urllib.parse import quote", script)
        self.assertIn("admin)", dev)

    def test_authenticated_landing_page_exists_for_login_redirect(self):
        page = (PROJECT_ROOT / "web/workspaces/main.xhtml").read_text(
            encoding="utf-8"
        )

        self.assertIn('/WEB-INF/layouts/layout.xhtml', page)
        self.assertIn("관제 대시보드", page)

    def test_authenticated_dashboard_routes_require_a_login(self):
        script = (PROJECT_ROOT / "scripts/local/ada-dev").read_text(
            encoding="utf-8"
        )

        self.assertIn("<permission>logged-user</permission>", script)
        self.assertIn("<url-pattern>/workspaces/.*</url-pattern>", script)
        self.assertIn("<filter-name>auth-filter</filter-name>", script)
        self.assertIn("<url-pattern>/workspaces/*.html</url-pattern>", script)
        self.assertLess(script.index("</application>"), script.index("<url-policy>"))

    def test_account_management_is_served_only_through_authenticated_awa_route(self):
        applications = (PROJECT_ROOT / "src/radar-web-applications.adb").read_text(
            encoding="utf-8"
        )
        spec = (PROJECT_ROOT / "src/radar-web-applications.ads").read_text(
            encoding="utf-8"
        )
        script = (PROJECT_ROOT / "scripts/local/ada-dev").read_text(
            encoding="utf-8"
        )

        self.assertIn('Name => "accounts"', applications)
        self.assertIn("Account_Admin", spec)
        self.assertIn("/account-management", script)
        self.assertIn("logged-user", script)
        self.assertIn('<filter-name>service</filter-name>', script)

    def test_account_management_checks_admin_role_on_the_server(self):
        accounts = (PROJECT_ROOT / "src/radar-accounts-servlets.adb").read_text(
            encoding="utf-8"
        )

        self.assertIn("AWA.Services.Contexts.Current", accounts)
        self.assertIn("radar_user_role", accounts)
        self.assertIn("SC_FORBIDDEN", accounts)
        self.assertIn("Create_Access_Key", accounts)
        self.assertIn("Message.Send", accounts)

    def test_account_management_cannot_remove_the_current_or_last_admin(self):
        accounts = (PROJECT_ROOT / "src/radar-accounts-servlets.adb").read_text(
            encoding="utf-8"
        )

        self.assertIn("현재 로그인한 관리자의 권한은 내릴 수 없습니다.", accounts)
        self.assertIn("마지막 관리자 권한은 내릴 수 없습니다.", accounts)
        self.assertIn("SELECT COUNT(*) FROM radar_user_role WHERE role = 'admin'", accounts)

    def test_duplicate_account_invitation_is_reported_without_creating_another_user(self):
        accounts = (PROJECT_ROOT / "src/radar-accounts-servlets.adb").read_text(
            encoding="utf-8"
        )

        self.assertIn(
            "when AWA.Users.Services.User_Exist =>\n         raise;", accounts
        )
        self.assertIn("이미 등록된 이메일입니다.", accounts)


    def test_personal_settings_route_is_registered_for_authenticated_users(self):
        script = (PROJECT_ROOT / "scripts/local/ada-dev").read_text(encoding="utf-8")
        applications = (PROJECT_ROOT / "src/radar-web-applications.adb").read_text(
            encoding="utf-8"
        )

        self.assertIn('Name => "preferences"', applications)
        self.assertIn("/preferences", script)

    def test_personal_settings_are_bound_to_the_authenticated_user(self):
        settings = (PROJECT_ROOT / "src/radar-settings-servlets.adb").read_text(
            encoding="utf-8"
        )

        self.assertIn("Get_User_Identifier", settings)
        self.assertIn("radar_user_settings", settings)
        self.assertIn("ON CONFLICT (user_id)", settings)
        self.assertIn("csrf", settings.lower())


    def test_collection_settings_are_persisted_and_restricted_to_admins(self):
        migration = (
            PROJECT_ROOT
            / "db/migrate/radar_practice/3/001-postgresql-opensky-collection-settings.sql"
        ).read_text(encoding="utf-8")
        servlet = (PROJECT_ROOT / "src/radar-collection-servlets.adb").read_text(
            encoding="utf-8"
        )
        script = (PROJECT_ROOT / "scripts/local/ada-dev").read_text(
            encoding="utf-8"
        )

        self.assertIn("radar_collection_config", migration)
        self.assertIn("min_latitude", migration)
        self.assertIn("max_longitude", migration)
        self.assertIn("poll_seconds", migration)
        self.assertIn("Is_Admin", servlet)
        self.assertIn("radar_collection_config", servlet)
        self.assertIn("/collection-settings", script)

    def test_collection_settings_reject_invalid_coordinates_and_intervals(self):
        servlet = (PROJECT_ROOT / "src/radar-collection-servlets.adb").read_text(
            encoding="utf-8"
        )

        self.assertIn("-90.0", servlet)
        self.assertIn("90.0", servlet)
        self.assertIn("-180.0", servlet)
        self.assertIn("180.0", servlet)
        self.assertIn("Poll_Seconds < 10", servlet)
        self.assertIn("Poll_Seconds > 3_600", servlet)


if __name__ == "__main__":
    unittest.main()
