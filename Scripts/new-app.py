#!/usr/bin/env python3
"""Makes a new Kaizōsha app that is built on KaizoshaInterfaceKit and ready to ship.

    python3 Scripts/new-app.py "My App" org.kaizosha.MyApp
    python3 Scripts/new-app.py "My App" org.kaizosha.MyApp --to ../MyApp --category public.app-category.productivity

The app opens the Kaizōsha way (arrows, the mark, Start), has Preferences,
How to Use, App Version and Credits from the kit, an icon to replace, a
privacy manifest, a Settings page for appearance and haptics, UI tests for
the kit's rules, and a ship.json, so `ship.py all` puts it on TestFlight.
Its Xcode project is generated from app.json by its own
Scripts/generate-project.py. The folder must not exist yet.
"""
import argparse
import re
import shutil
import subprocess
import sys
from pathlib import Path

KIT = Path(__file__).resolve().parents[1]
TEMPLATE = KIT / "Template"
EXAMPLE_RESOURCES = KIT / "Example" / "Resources"
TEXT = {".swift", ".json", ".md", ".py", ".plist", ".xcprivacy", ""}


def kit_version():
    """The newest release of the kit, which the app will require."""
    tags = subprocess.run(["git", "tag", "--sort=-v:refname"], cwd=KIT, capture_output=True, text=True).stdout.split()
    released = [t for t in tags if re.fullmatch(r"\d+\.\d+\.\d+", t)]
    if not released:
        sys.exit("The kit has no release tag to require.")
    return released[0]


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("name", help="the name people see, such as TL;Pinch")
    parser.add_argument("bundle_id", help="such as org.kaizosha.MyApp")
    parser.add_argument("--to", type=Path, help="the new folder (default: beside the kit, named after the app)")
    parser.add_argument("--team", default="564DV375U4", help="the Apple developer team")
    parser.add_argument("--category", default="public.app-category.utilities", help="the App Store category type")
    parser.add_argument("--kit-version", default=None, help="the kit release to require (default: the newest tag)")
    arguments = parser.parse_args()

    product = re.sub(r"[^A-Za-z0-9]", "", arguments.name)
    if not product or not product[0].isalpha():
        sys.exit("The name needs letters to make a product name from.")
    if not re.fullmatch(r"[A-Za-z0-9.-]+", arguments.bundle_id):
        sys.exit("A bundle identifier has letters, digits, dots and hyphens only.")
    destination = (arguments.to or KIT.parent / product).resolve()
    if destination.exists():
        sys.exit(f"{destination} exists already.")
    values = {
        "{{NAME}}": arguments.name,
        "{{PRODUCT}}": product,
        "{{BUNDLE_ID}}": arguments.bundle_id,
        "{{TEAM}}": arguments.team,
        "{{CATEGORY}}": arguments.category,
        "{{KIT_VERSION}}": arguments.kit_version or kit_version(),
    }

    def fill(text):
        for key, value in values.items():
            text = text.replace(key, value)
        return text

    for source in sorted(TEMPLATE.rglob("*")):
        if source.is_dir() or source.name == ".DS_Store":
            continue
        relative = source.relative_to(TEMPLATE)
        target = destination / (".gitignore" if relative.as_posix() == "gitignore" else relative)
        target.parent.mkdir(parents=True, exist_ok=True)
        if source.suffix in TEXT:
            target.write_text(fill(source.read_text()))
        else:
            shutil.copy2(source, target)

    # The kit's own privacy manifest, Settings page and icon to start from.
    resources = destination / "Resources"
    resources.mkdir(parents=True, exist_ok=True)
    shutil.copy2(EXAMPLE_RESOURCES / "PrivacyInfo.xcprivacy", resources / "PrivacyInfo.xcprivacy")
    shutil.copytree(EXAMPLE_RESOURCES / "InterfaceKit.icon", resources / "AppIcon.icon")
    shutil.copytree(EXAMPLE_RESOURCES / "Settings.bundle", resources / "Settings.bundle")
    for plist in (resources / "Settings.bundle").glob("*.plist"):
        plist.write_text(plist.read_text().replace("InterfaceKit", arguments.name))

    subprocess.run([sys.executable, "Scripts/generate-project.py"], cwd=destination, check=True, stdout=subprocess.DEVNULL)
    subprocess.run(["git", "init", "--quiet", "--initial-branch=main"], cwd=destination, check=True)
    print(f"""Made {arguments.name} at {destination}

Next:
  1. Write the app's words in App/AppContent.swift, and what Start's buttons open in App/SceneDelegate.swift.
  2. Replace Resources/AppIcon.icon with the app's icon (Icon Composer).
  3. Make the app in App Store Connect with the bundle identifier {arguments.bundle_id}.
  4. Commit, push to main, then: python3 {KIT / 'Scripts/ship.py'} all""")


if __name__ == "__main__":
    main()
