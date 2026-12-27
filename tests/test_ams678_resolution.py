#!/usr/bin/env python3
"""Unit tests for the AMS678 resolution selector root helper (no device needed)."""

from __future__ import annotations

import importlib.machinery
import importlib.util
import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
HELPER_PATH = ROOT / "tools" / "ams678-resolution-switcher" / "ams678-mode-helper"

loader = importlib.machinery.SourceFileLoader("ams678_mode_helper_test", str(HELPER_PATH))
spec = importlib.util.spec_from_loader(loader.name, loader)
helper = importlib.util.module_from_spec(spec)
sys.modules[loader.name] = helper
loader.exec_module(helper)


class HelperFixture(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        root = Path(self.tmp.name)
        helper.MODE_FILE = root / "etc" / "ams678-mode"
        helper.PHOC_INI = root / "etc" / "phosh" / "phoc.ini"
        helper.STOCK_PHOC_INI = root / "usr" / "share" / "phosh" / "phoc.ini"
        helper.STATE_DIR = root / "var" / "lib" / "ams678-mode-switcher"
        helper.BACKUP = helper.STATE_DIR / "backup.json"
        helper.HISTORY = helper.STATE_DIR / "history.log"
        helper.RUNNING = root / "sys" / "running-mode"

        helper.STOCK_PHOC_INI.parent.mkdir(parents=True)
        helper.STOCK_PHOC_INI.write_text(
            "# stock\n[output:Virtual-1]\nscale = 2\n", encoding="utf-8"
        )
        patch = mock.patch.object(helper, "require_root", lambda: None)
        patch.start()
        self.addCleanup(patch.stop)

    def backup(self):
        return json.loads(helper.BACKUP.read_text(encoding="utf-8"))


class PhocIniTests(HelperFixture):
    def test_parse_ignores_comments_and_other_sections(self):
        text = (
            "# [output:DSI-1] scale = 9\n"
            "[output:DSI-1]\n#scale = 3\n"
            "[output:Virtual-1]\nscale = 2\n"
        )
        self.assertIsNone(helper.parse_phoc_scale(text))

    def test_set_appends_section_when_missing(self):
        result = helper.set_phoc_scale("[output:Virtual-1]\nscale = 2\n", 2.0)
        self.assertIn("[output:DSI-1]\nscale = 2\n", result)
        self.assertEqual(helper.parse_phoc_scale(result), 2.0)
        self.assertIn("[output:Virtual-1]\nscale = 2", result)

    def test_set_updates_existing_scale_preserving_other_keys(self):
        original = "[output:DSI-1]\nscale = 3\nrotate = normal\n\n[output:DP-1]\nscale = 1\n"
        result = helper.set_phoc_scale(original, 2.5)
        self.assertIn("scale = 2.5\nrotate = normal", result)
        self.assertIn("[output:DP-1]\nscale = 1", result)
        self.assertEqual(helper.parse_phoc_scale(result), 2.5)
        self.assertEqual(result.count("[output:DSI-1]"), 1)

    def test_set_inserts_scale_into_existing_section_without_one(self):
        original = "[output:DSI-1]\nrotate = normal\n[output:DP-1]\nscale = 1\n"
        result = helper.set_phoc_scale(original, 3.0)
        self.assertIn("rotate = normal\nscale = 3\n", result)
        self.assertEqual(helper.parse_phoc_scale(result), 3.0)


class ApplyRestoreTests(HelperFixture):
    def test_first_apply_saves_original_and_sets_mode_and_scale(self):
        helper.apply_mode(1, scale=2.0, current_scale=3.0)
        self.assertEqual(helper.MODE_FILE.read_text(encoding="ascii"), "1\n")
        self.assertEqual(helper.parse_phoc_scale(helper.PHOC_INI.read_text(encoding="utf-8")), 2.0)
        backup = self.backup()
        self.assertEqual(backup["original_mode"], 3)
        self.assertEqual(backup["original_scale"], 3.0)
        self.assertIsNone(backup["mode_file_text"])
        self.assertIsNone(backup["phoc_text"])
        status = helper.get_status()
        self.assertEqual(status["configured"], 1)
        self.assertEqual(status["backup_mode"], 3)
        self.assertEqual(status["backup_scale"], 3.0)
        self.assertIn("apply 1 scale=2", helper.HISTORY.read_text(encoding="utf-8"))

    def test_first_apply_requires_current_scale(self):
        with self.assertRaises(helper.HelperError):
            helper.apply_mode(1, scale=2.0)
        self.assertFalse(helper.MODE_FILE.exists())
        self.assertFalse(helper.PHOC_INI.exists())
        self.assertFalse(helper.BACKUP.exists())

    def test_second_refresh_only_apply_keeps_scale_and_original_backup(self):
        helper.apply_mode(1, scale=2.0, current_scale=3.0)
        first_backup = helper.BACKUP.read_bytes()
        helper.apply_mode(0, current_scale=2.0)
        self.assertEqual(helper.MODE_FILE.read_text(encoding="ascii"), "0\n")
        self.assertEqual(helper.parse_phoc_scale(helper.PHOC_INI.read_text(encoding="utf-8")), 2.0)
        self.assertEqual(helper.BACKUP.read_bytes(), first_backup)

    def test_restore_deletes_files_when_original_had_none(self):
        helper.apply_mode(1, scale=2.0, current_scale=3.0)
        helper.restore_backup()
        self.assertFalse(helper.MODE_FILE.exists())
        self.assertFalse(helper.PHOC_INI.exists())
        self.assertTrue(helper.BACKUP.exists())
        self.assertEqual(helper.get_status()["configured"], 3)

    def test_existing_configuration_is_backed_up_verbatim(self):
        helper.MODE_FILE.parent.mkdir(parents=True)
        helper.MODE_FILE.write_text("2\n", encoding="ascii")
        helper.PHOC_INI.parent.mkdir(parents=True)
        original_phoc = "# my config\n[output:DSI-1]\nscale = 2.5\nrotate = normal\n"
        helper.PHOC_INI.write_text(original_phoc, encoding="utf-8")
        helper.apply_mode(1, scale=2.0, current_scale=2.5)
        backup = self.backup()
        self.assertEqual(backup["original_mode"], 2)
        self.assertEqual(backup["mode_file_text"], "2\n")
        self.assertEqual(backup["phoc_text"], original_phoc)
        helper.restore_backup()
        self.assertEqual(helper.MODE_FILE.read_text(encoding="ascii"), "2\n")
        self.assertEqual(helper.PHOC_INI.read_text(encoding="utf-8"), original_phoc)

    def test_backup_is_created_at_most_once(self):
        helper.apply_mode(1, scale=2.0, current_scale=3.0)
        first = helper.BACKUP.read_bytes()
        helper.apply_mode(2, scale=3.0, current_scale=2.0)
        self.assertEqual(helper.BACKUP.read_bytes(), first)

    def test_invalid_mode_is_rejected_before_editing(self):
        with self.assertRaises(helper.HelperError):
            helper.apply_mode(4, scale=2.0, current_scale=3.0)
        self.assertFalse(helper.MODE_FILE.exists())
        self.assertFalse(helper.BACKUP.exists())

    def test_restore_without_backup_is_rejected(self):
        with self.assertRaises(helper.HelperError):
            helper.restore_backup()

    def test_status_handles_missing_optional_files(self):
        helper.RUNNING.parent.mkdir(parents=True)
        helper.RUNNING.write_text("3\n", encoding="ascii")
        status = helper.get_status()
        self.assertEqual(status["running"], 3)
        self.assertEqual(status["configured"], 3)
        self.assertIsNone(status["phoc_scale"])
        self.assertFalse(status["backup_present"])
        self.assertEqual(len(status["modes"]), 4)


if __name__ == "__main__":
    unittest.main()
