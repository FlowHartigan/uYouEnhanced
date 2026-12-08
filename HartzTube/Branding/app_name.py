"""Set and verify the installed app label without changing its identity."""
import argparse
import pathlib
import plistlib
import re
import subprocess
import tempfile
import zipfile

NAME = "HartzTube"
BUNDLE_ID = "com.dumstube.uyou.test"
KEYS = ("CFBundleDisplayName", "CFBundleName")


def read_plist(data):
    try:
        values = plistlib.loads(data)
    except plistlib.InvalidFileException:
        # Legacy InfoPlist.strings files can be UTF-16/OpenStep.
        values = plistlib.loads(subprocess.run(
            ["plutil", "-convert", "xml1", "-o", "-", "--", "-"],
            input=data, capture_output=True, check=True,
        ).stdout)
    if not isinstance(values, dict):
        raise ValueError("Expected a plist dictionary")
    return values


def app_metadata(archive):
    root, = [name for name in archive.namelist()
             if re.fullmatch(r"Payload/[^/]+\.app/Info\.plist", name)]
    prefix = root.removesuffix("Info.plist")
    localized = [name for name in archive.namelist()
                 if name.startswith(prefix)
                 and re.fullmatch(r"[^/]+\.lproj/InfoPlist\.strings", name[len(prefix):])]
    return root, localized


def update(ipa):
    with tempfile.TemporaryDirectory() as work, zipfile.ZipFile(ipa) as archive:
        root, localized = app_metadata(archive)
        changed = []
        for member in [root, *localized]:
            info = read_plist(archive.read(member))
            if member == root and info.get("CFBundleIdentifier") != BUNDLE_ID:
                raise ValueError("Refusing to edit an IPA with an unexpected bundle ID")
            if member != root and not any(key in info for key in KEYS):
                continue
            for key in KEYS:
                info[key] = NAME
            target = pathlib.Path(work, member)
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(plistlib.dumps(info, fmt=plistlib.FMT_BINARY))
            changed.append(member)
        archive.close()
        subprocess.run(["zip", "-q", str(ipa), *changed], cwd=work, check=True)


def verify(ipa):
    with zipfile.ZipFile(ipa) as archive:
        root, localized = app_metadata(archive)
        info = read_plist(archive.read(root))
        if info.get("CFBundleIdentifier") != BUNDLE_ID:
            raise ValueError("Bundle ID changed")
        for member in [root, *localized]:
            values = read_plist(archive.read(member))
            if member != root and not any(key in values for key in KEYS):
                continue
            if any(values.get(key) != NAME for key in KEYS):
                raise ValueError(f"{member} can override the app name")
        print(f"Installed app name: {NAME}; bundle ID unchanged: {BUNDLE_ID}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ipa", type=pathlib.Path)
    parser.add_argument("--verify-only", action="store_true")
    args = parser.parse_args()
    ipa = args.ipa.resolve()
    if not args.verify_only:
        update(ipa)
    verify(ipa)


if __name__ == "__main__":
    main()
