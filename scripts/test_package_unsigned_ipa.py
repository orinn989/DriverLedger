import plistlib
import tempfile
import unittest
import zipfile
from pathlib import Path

from package_unsigned_ipa import package


class IPAPackagingTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name)
        self.app = self.root / "DriveLedger.app"
        self.app.mkdir()
        self.info = {
            "CFBundleSupportedPlatforms": ["iPhoneOS"],
            "MinimumOSVersion": "17.0",
            "CFBundleExecutable": "DriveLedger",
            "CFBundleIdentifier": "com.driveledger.app",
            "CFBundleShortVersionString": "1.0",
            "CFBundleVersion": "1",
        }
        (self.app / "DriveLedger").write_bytes(b"packaging test fixture, not an iOS binary")
        (self.app / "DriveLedger").chmod(0o755)

    def tearDown(self):
        self.temporary.cleanup()

    def write_info(self):
        (self.app / "Info.plist").write_bytes(plistlib.dumps(self.info))

    def test_payload_structure_and_metadata(self):
        self.write_info()
        output = self.root / "output" / "DriveLedger.ipa"
        metadata = package(self.app, output)
        with zipfile.ZipFile(output) as archive:
            self.assertEqual(set(archive.namelist()), {
                "Payload/DriveLedger.app/DriveLedger", "Payload/DriveLedger.app/Info.plist"})
            self.assertIsNone(archive.testzip())
        self.assertEqual(metadata["minimumIOS"], "17.0")
        self.assertFalse(metadata["signed"])
        self.assertFalse(metadata["cloudKitConfigured"])
        self.assertEqual(len(metadata["sha256"]), 64)

    def test_simulator_build_is_rejected(self):
        self.info["CFBundleSupportedPlatforms"] = ["iPhoneSimulator"]
        self.write_info()
        with self.assertRaisesRegex(ValueError, "iPhoneOS"):
            package(self.app, self.root / "invalid.ipa")

    def test_profile_and_cloud_configuration_are_rejected(self):
        self.write_info()
        (self.app / "embedded.mobileprovision").write_bytes(b"test fixture")
        with self.assertRaisesRegex(ValueError, "unsigned"):
            package(self.app, self.root / "invalid.ipa")
        (self.app / "embedded.mobileprovision").unlink()
        self.info["DriveLedgerCloudKitContainerIdentifier"] = "iCloud.invalid.test"
        self.write_info()
        with self.assertRaisesRegex(ValueError, "CloudKit"):
            package(self.app, self.root / "invalid.ipa")


if __name__ == "__main__":
    unittest.main()
