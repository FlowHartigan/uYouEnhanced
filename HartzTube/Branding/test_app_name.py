import pathlib
import plistlib
import tempfile
import unittest
import zipfile

from app_name import app_metadata, BUNDLE_ID, NAME, read_plist, update, verify


class AppNameTest(unittest.TestCase):
    def make_ipa(self, path, bundle_id=BUNDLE_ID):
        root = "Payload/YouTube.app/"
        with zipfile.ZipFile(path, "w") as archive:
            archive.writestr(root + "Info.plist", plistlib.dumps({
                "CFBundleIdentifier": bundle_id,
                "CFBundleDisplayName": "DumsTube Test",
                "CFBundleVersion": "123",
            }))
            archive.writestr(root + "fr.lproj/InfoPlist.strings", plistlib.dumps({
                "CFBundleDisplayName": "YouTube",
                "NSCameraUsageDescription": "Caméra",
            }, fmt=plistlib.FMT_BINARY))
            archive.writestr(root + "en.lproj/InfoPlist.strings", plistlib.dumps({
                "CFBundleName": "YouTube",
            }))
            archive.writestr(root + "de.lproj/InfoPlist.strings", plistlib.dumps({
                "NSCameraUsageDescription": "Kamera",
            }))
            archive.writestr(root + "PlugIns/Test.appex/Info.plist", b"unchanged")
        return root

    def test_existing_names_and_localization_cannot_override_brand(self):
        with tempfile.TemporaryDirectory() as work:
            ipa = pathlib.Path(work, "test.ipa")
            root = self.make_ipa(ipa)
            with self.assertRaises(ValueError):
                verify(ipa)
            update(ipa)
            verify(ipa)
            with zipfile.ZipFile(ipa) as archive:
                top, _ = app_metadata(archive)
                info = read_plist(archive.read(top))
                self.assertEqual(info["CFBundleVersion"], "123")
                self.assertEqual(info["CFBundleIdentifier"], BUNDLE_ID)
                lang = read_plist(archive.read(root + "fr.lproj/InfoPlist.strings"))
                self.assertEqual(lang["CFBundleDisplayName"], NAME)
                self.assertEqual(lang["NSCameraUsageDescription"], "Caméra")
                self.assertEqual(archive.read(root + "PlugIns/Test.appex/Info.plist"), b"unchanged")

    def test_rejects_another_bundle(self):
        with tempfile.TemporaryDirectory() as work:
            ipa = pathlib.Path(work, "test.ipa")
            self.make_ipa(ipa, "com.example.other")
            before = ipa.read_bytes()
            with self.assertRaises(ValueError):
                update(ipa)
            self.assertEqual(ipa.read_bytes(), before)

    def test_legacy_strings_read_as_dictionary(self):
        legacy = '"CFBundleDisplayName" = "YouTube";\n"NSCameraUsageDescription" = "Caméra";'.encode("utf-16")
        self.assertEqual(read_plist(legacy)["NSCameraUsageDescription"], "Caméra")


if __name__ == "__main__":
    unittest.main()
