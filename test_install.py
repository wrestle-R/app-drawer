import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import install


class DrawerInstall(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        for name in ("Overview.qml", "SearchBar.qml", "SearchWidget.qml"):
            (self.root / name).write_bytes((install.HERE / name).read_bytes())

    def test_preview_and_rerun(self):
        self.assertEqual(install.install(self.root), 1)
        self.assertFalse((self.root / "AppDrawer.qml").exists())
        self.assertEqual(install.install(self.root, True), 1)
        self.assertEqual(install.install(self.root, True), 0)

    def test_local_changes_abort_before_any_write(self):
        (self.root / "Overview.qml").write_text("custom")
        with self.assertRaises(ValueError):
            install.install(self.root, True)
        self.assertFalse((self.root / "AppDrawer.qml").exists())

    def test_symlink_target_is_never_followed(self):
        (self.root / "AppDrawer.qml").symlink_to(self.root / "Overview.qml")
        with self.assertRaises(ValueError):
            install.install(self.root, True)

    def test_failed_replace_leaves_original_tree(self):
        with patch.object(install.os, "replace", side_effect=OSError):
            with self.assertRaises(OSError):
                install.install(self.root, True)
        self.assertEqual(install.install(self.root), 1)
