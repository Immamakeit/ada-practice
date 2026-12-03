import unittest
from pathlib import Path


PROJECT_ROOT = Path(__file__).resolve().parents[1]


class AlireBuildContractTests(unittest.TestCase):
    def test_application_manifest_declares_web_and_postgresql_dependencies(self):
        manifest = (PROJECT_ROOT / "alire.toml").read_text(encoding="utf-8")

        self.assertIn('awa = "^2.5.0"', manifest)
        self.assertIn('ado_postgresql = "^2.5.0"', manifest)
        self.assertIn('servletada_aws = "^1.8.2"', manifest)
        self.assertIn('wikiada = "1.4.1"', manifest)

    def test_development_image_contains_compatible_alire_toolchain(self):
        dockerfile = (PROJECT_ROOT / "scripts/local/Dockerfile").read_text(
            encoding="utf-8"
        )

        self.assertIn("ubuntu:resolute", dockerfile)
        self.assertIn("gnat-12", dockerfile)
        self.assertIn("git", dockerfile)
        self.assertIn("gprbuild", dockerfile)
        self.assertIn('ARG ALIRE_VERSION=2.1.1', dockerfile)
        self.assertIn("alr-${ALIRE_VERSION}-bin-x86_64-linux.zip", dockerfile)
        self.assertIn("sha256sum --check", dockerfile)

    def test_local_build_uses_alire_and_relocates_artifacts_to_build_volume(self):
        script = (PROJECT_ROOT / "scripts/local/ada-dev").read_text(
            encoding="utf-8"
        )

        self.assertIn("alr build", script)
        self.assertIn("--relocate-build-tree=/build", script)
        self.assertIn("MAKEFLAGS", script)
        self.assertIn("-XUTIL_TIME_64=no", script)
        self.assertNotIn("gprbuild -p", script)

    def test_compose_keeps_generated_alire_files_in_the_build_volume(self):
        compose = (PROJECT_ROOT / "compose.yaml").read_text(encoding="utf-8")
        dockerfile = (PROJECT_ROOT / "scripts/local/Dockerfile").read_text(
            encoding="utf-8"
        )

        self.assertIn("build:/workspace/alire", compose)
        self.assertIn("build:/workspace/config", compose)
        self.assertIn("context: .", compose)
        self.assertIn("COPY alire/alire.lock /opt/ada-project/alire.lock", dockerfile)


if __name__ == "__main__":
    unittest.main()
