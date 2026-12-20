import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import install


class DrawerInstall(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        shell = Path(folder.name)
        self.root = shell / "modules/ii/overview"
        self.root.mkdir(parents=True)
        (shell / "services").mkdir()
        self.launcher = shell / "services/LauncherSearch.qml"
        self.launcher.write_text("function resultAt() {}\nfunction launchDesktopEntry(entry) { return entry.workingDirectory }")
        (shell / "services/Cliphist.qml").write_text("function beginPicker() {}\nfunction closePicker() {}")
        for name in ("Overview.qml", "SearchBar.qml", "SearchWidget.qml"):
            (self.root / name).write_bytes((install.HERE / name).read_bytes())

    def test_missing_clipboard_layer_stops_before_writes(self):
        for version in ("", "function resultAt() {}", "function resultAt() {}\nfunction launchDesktopEntry() {}"):
            self.launcher.write_text(version)
            with self.assertRaisesRegex(ValueError, "customizations.py install"):
                install.install(self.root, True)
            self.assertFalse((self.root / "AppDrawer.qml").exists())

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
