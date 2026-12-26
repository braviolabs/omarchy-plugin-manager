#!/usr/bin/env python3
"""Tests for helpers/packages_helper.py."""
import json
from pathlib import Path
import subprocess
import sys
import unittest

HELPER = Path(__file__).resolve().parents[1] / "helpers" / "packages_helper.py"


class PackagesHelperTests(unittest.TestCase):
    def run_helper(self, *args):
        proc = subprocess.run(
            [sys.executable, str(HELPER), *args],
            capture_output=True,
            text=True,
            timeout=30,
        )
        return proc.returncode, json.loads(proc.stdout)

    def test_featured_returns_shelves_and_installed_count(self):
        rc, data = self.run_helper("featured")
        self.assertEqual(rc, 0)
        self.assertTrue(data["ok"])
        self.assertGreater(data["installedCount"], 0)
        self.assertGreaterEqual(len(data["shelves"]), 3)
        for shelf in data["shelves"]:
            self.assertIn("title", shelf)
            self.assertGreater(len(shelf["packages"]), 0)
            for pkg in shelf["packages"]:
                self.assertIn("name", pkg)
                self.assertIn("installed", pkg)
                self.assertIn("source", pkg)

    def test_search_repo_finds_pacman(self):
        rc, data = self.run_helper("search", "pacman", "--source", "repo", "--limit", "10")
        self.assertEqual(rc, 0)
        self.assertTrue(data["ok"])
        names = [r["name"] for r in data["results"]]
        self.assertIn("pacman", names)

    def test_installed_explicit_and_safety_flags(self):
        rc, data = self.run_helper("installed", "--filter", "all", "--query", "pacman")
        self.assertEqual(rc, 0)
        self.assertTrue(data["ok"])
        matches = [p for p in data["packages"] if p["name"] == "pacman"]
        self.assertEqual(len(matches), 1)
        self.assertTrue(matches[0]["critical"])
        self.assertFalse(matches[0]["removable"])

    def test_info_returns_package_metadata(self):
        rc, data = self.run_helper("info", "pacman")
        self.assertEqual(rc, 0)
        self.assertTrue(data["ok"])
        pkg = data["package"]
        self.assertEqual(pkg["name"], "pacman")
        self.assertTrue(pkg["installed"])
        self.assertTrue(pkg["critical"])
        self.assertFalse(pkg["removable"])
        self.assertNotEqual(pkg["version"], "")

    def test_info_rejects_invalid_name(self):
        rc, data = self.run_helper("info", "bad;rm -rf /")
        self.assertEqual(rc, 1)
        self.assertFalse(data["ok"])


if __name__ == "__main__":
    unittest.main()
