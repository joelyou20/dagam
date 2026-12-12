"""Regression tests for CI failure detection, generated sidecars and source discovery."""

import contextlib
import io
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
from check_generated import GROUPS, changed_outputs
from install_godot import distribution
from run_godot import run_checked
from style_scope import maintained_gdscript


class GodotRunnerTests(unittest.TestCase):
    def run_script(self, script, timeout=3):
        with tempfile.TemporaryDirectory() as folder:
            log = Path(folder) / "test.log"
            with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(
                io.StringIO()
            ):
                status = run_checked([sys.executable, "-c", script], timeout, log)
            return status, log.read_text()

    def test_success(self):
        self.assertEqual(self.run_script("print('passed')"), (0, "passed\n"))

    def test_runtime_error_with_zero_exit(self):
        status, output = self.run_script(
            "print('SCRIPT ERROR: invalid dictionary field')"
        )
        self.assertEqual(status, 1)
        self.assertIn("invalid dictionary", output)

    def test_process_failure(self):
        status, _ = self.run_script("raise SystemExit(7)")
        self.assertEqual(status, 7)

    def test_timeout_is_a_failure_and_keeps_output(self):
        status, output = self.run_script(
            "import time; print('started', flush=True); time.sleep(5)", 0.1
        )
        self.assertEqual(status, 124)
        self.assertIn("started", output)


class GenerationTests(unittest.TestCase):
    def test_card_manifest_includes_tooltip_sidecar(self):
        self.assertIn("Resources/Battle/item_keyword_regions.json", GROUPS["cards"][1])

    def test_stale_and_missing_sidecars_fail_drift_check(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            subprocess.run(["git", "init", "-q", root], check=True)
            sidecar = root / "regions.json"
            sidecar.write_text("original")
            subprocess.run(["git", "-C", root, "add", "regions.json"], check=True)
            subprocess.run(
                [
                    "git",
                    "-C",
                    root,
                    "-c",
                    "user.name=CI",
                    "-c",
                    "user.email=ci@example.test",
                    "commit",
                    "-qm",
                    "fixture",
                ],
                check=True,
            )
            self.assertEqual(changed_outputs(["regions.json"], root), "")
            sidecar.write_text("stale")
            self.assertIn("regions.json", changed_outputs(["regions.json"], root))
            sidecar.unlink()
            self.assertIn("regions.json", changed_outputs(["regions.json"], root))

    def test_new_outputs_are_not_ignored(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            subprocess.run(["git", "init", "-q", root], check=True)
            (root / "new.json").write_text("{}")
            self.assertIn("new.json", changed_outputs(["new.json"], root))

    def test_native_distributions_match_supported_hosts(self):
        self.assertTrue(distribution("Darwin")[1].endswith("/MacOS/Godot"))
        self.assertTrue(distribution("Windows")[1].endswith("_console.exe"))
        self.assertTrue(distribution("Linux")[1].endswith("linux.x86_64"))
        with self.assertRaises(ValueError):
            distribution("Unsupported")


class StyleDiscoveryTests(unittest.TestCase):
    def test_new_domains_and_battle_tests_are_checked_without_allowlist_edits(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            legacy = root / "tools/ci/legacy_style_files.txt"
            legacy.parent.mkdir(parents=True)
            legacy.write_text("Scripts/Old.gd\n")
            for name in [
                "Scripts/Content/New.gd",
                "Tests/Battle/New.gd",
                "Scripts/Old.gd",
            ]:
                path = root / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.touch()
            paths = [
                path.relative_to(root).as_posix() for path in maintained_gdscript(root)
            ]
            self.assertEqual(paths, ["Scripts/Content/New.gd", "Tests/Battle/New.gd"])


if __name__ == "__main__":
    unittest.main()
