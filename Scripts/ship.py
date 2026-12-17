#!/usr/bin/env python3
"""Ships a Kaizōsha app to TestFlight the same way every time.

Run it from the app's repository, which holds a ship.json (see below), with
the kit checked out beside it:

    python3 ../InterfaceKit/Scripts/ship.py check       # what would ship, and whether it can
    python3 ../InterfaceKit/Scripts/ship.py bump        # raise the build number by one
    python3 ../InterfaceKit/Scripts/ship.py all         # check, archive, upload, testflight

or one step at a time: archive, upload, testflight. It never submits anything
for App Review, never expires a build and never changes the App Store listing.

ship.json:

    {
      "project": "MyApp.xcodeproj",
      "scheme": "MyApp",
      "groups": ["Kon's Testing"],
      "whatToTest": "Docs/WHAT-TO-TEST.md",
      "verify": ["python3", "Scripts/verify-release.py", "{app}"],
      "buildNumberFiles": ["app.json"],
      "generate": ["python3", "Scripts/generate-project.py"]
    }

Only project (or workspace) and scheme are needed. groups are TestFlight group
names, every internal group when left out. whatToTest defaults to
Docs/WHAT-TO-TEST.md. verify runs on the archived app, {app} standing for its
path. buildNumberFiles are what bump edits, the project file when left out;
generate runs after bump, for a project made from app.json.

The rules it keeps: only a clean checkout that is pushed to its upstream
ships, so every build on TestFlight is a commit on main; a build number is
used once; the archive's app passes the app's own verifier; and What to Test
comes from a file in the repository, so it is reviewed with the change.
App Store Connect keys are read as asc.py says.
"""
import argparse
import json
import plistlib
import re
import shlex
import subprocess
import sys
import tempfile
import time
from datetime import date
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import asc  # noqa: E402

EDITABLE = {"PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED", "INVALID_BINARY"}


class App:
    def __init__(self, root):
        self.root = root.resolve()
        path = self.root / "ship.json"
        if not path.exists():
            sys.exit(f"No ship.json in {self.root}")
        self.config = json.loads(path.read_text())
        self._settings = None
        self._app_id = None

    # MARK: Project

    @property
    def container(self):
        if "workspace" in self.config:
            return ["-workspace", self.config["workspace"]]
        return ["-project", self.config["project"]]

    @property
    def scheme(self):
        return self.config["scheme"]

    @property
    def settings(self):
        """Release build settings of the scheme's app target."""
        if self._settings is None:
            output = run(["xcodebuild", "-showBuildSettings", "-json", *self.container, "-scheme", self.scheme,
                          "-configuration", "Release", "-destination", "generic/platform=iOS"],
                         cwd=self.root, capture=True)
            targets = json.loads(output)
            app = next((t for t in targets if t["buildSettings"].get("WRAPPER_EXTENSION") == "app"), targets[0])
            self._settings = app["buildSettings"]
        return self._settings

    @property
    def version(self):
        return self.settings["MARKETING_VERSION"]

    @property
    def build(self):
        return self.settings["CURRENT_PROJECT_VERSION"]

    @property
    def bundle_id(self):
        return self.settings["PRODUCT_BUNDLE_IDENTIFIER"]

    @property
    def team(self):
        return self.settings["DEVELOPMENT_TEAM"]

    @property
    def archive_path(self):
        folder = Path.home() / "Library/Developer/Xcode/Archives" / date.today().isoformat()
        return folder / f"{self.scheme} {self.version} ({self.build}).xcarchive"

    # MARK: App Store Connect

    @property
    def app_id(self):
        if self._app_id is None:
            apps = asc.data("GET", f"/v1/apps?filter[bundleId]={self.bundle_id}&fields[apps]=bundleId")
            apps = [a for a in apps if a["attributes"]["bundleId"] == self.bundle_id]
            if not apps:
                sys.exit(f"No app with the bundle identifier {self.bundle_id} in App Store Connect")
            self._app_id = apps[0]["id"]
        return self._app_id

    def uploaded(self, build=None):
        """The builds of this version in App Store Connect, or the one with the given number."""
        path = (f"/v1/builds?filter[app]={self.app_id}&filter[preReleaseVersion.version]={self.version}"
                f"&fields[builds]=version,processingState&limit=200")
        if build:
            path += f"&filter[version]={build}"
        return asc.data("GET", path)


def run(command, cwd=None, capture=False, log=None):
    """Runs a command, stopping with its output when it fails."""
    print("$", " ".join(shlex.quote(str(c)) for c in command), flush=True)
    if log:
        with open(log, "w") as handle:
            result = subprocess.run(command, cwd=cwd, stdout=handle, stderr=subprocess.STDOUT)
        if result.returncode != 0:
            tail = Path(log).read_text(errors="ignore").splitlines()[-30:]
            sys.exit("\n".join(tail) + f"\nFailed; the whole log is {log}")
        return Path(log).read_text(errors="ignore")
    result = subprocess.run(command, cwd=cwd, text=True, capture_output=capture)
    if result.returncode != 0:
        sys.exit((result.stdout or "") + (result.stderr or "") + "\nFailed: " + " ".join(map(str, command)))
    return result.stdout


def git(app, *arguments):
    return run(["git", *arguments], cwd=app.root, capture=True).strip()


# MARK: Steps

def check(app, allow_unpushed=False):
    print(f"{app.scheme} {app.version} ({app.build}), {app.bundle_id}, team {app.team}")
    if git(app, "status", "--porcelain"):
        sys.exit("The checkout has changes that are not committed. Commit them, push, then ship.")
    if not allow_unpushed:
        git(app, "fetch", "--quiet")
        upstream = git(app, "rev-parse", "--abbrev-ref", "@{upstream}")
        if git(app, "rev-parse", "HEAD") != git(app, "rev-parse", "@{upstream}"):
            sys.exit(f"HEAD is not what {upstream} has. Push first, so the build is a commit on it.")
    numbers = [int(b["attributes"]["version"]) for b in app.uploaded() if b["attributes"]["version"].isdigit()]
    if numbers and int(app.build) <= max(numbers):
        sys.exit(f"Build {app.build} is not above {max(numbers)}, the highest uploaded for {app.version}. "
                 f"Run bump, commit and push.")
    notes = what_to_test(app)
    print(f"What to Test, {len(notes)} characters:\n{notes}\n")
    print("Ready to ship.")


def what_to_test(app):
    path = app.root / app.config.get("whatToTest", "Docs/WHAT-TO-TEST.md")
    if not path.exists():
        sys.exit(f"No What to Test at {path.relative_to(app.root)}: write what testers should try in this build.")
    lines = [line for line in path.read_text().splitlines() if not line.startswith("# ")]
    text = "\n".join(lines).strip()
    if not text:
        sys.exit(f"{path.relative_to(app.root)} is empty.")
    if len(text) > 4000:
        sys.exit(f"{path.relative_to(app.root)} has {len(text)} characters; TestFlight takes 4,000.")
    return text


def bump(app):
    files = app.config.get("buildNumberFiles", [app.config.get("project", "") + "/project.pbxproj"])
    current = int(app.build)
    for name in files:
        path = app.root / name
        text = path.read_text()
        # app.json's "build"; otherwise a build setting, or a generator's `build_number = '12'`.
        patterns = ([r'("build"\s*:\s*)(\d+)()'] if name.endswith(".json")
                    else [r'(CURRENT_PROJECT_VERSION\s*=\s*"?)(\d+)("?)', r'''(\bbuild_number\s*=\s*['"])(\d+)(['"])'''])
        pattern = next((re.compile(p) for p in patterns if re.search(p, text)), re.compile(patterns[0]))
        found = {int(m.group(2)) for m in pattern.finditer(text)}
        if found != {current}:
            sys.exit(f"{name} has build numbers {sorted(found)}, expected only {current}")
        path.write_text(pattern.sub(lambda m: f"{m.group(1)}{current + 1}{m.group(3)}", text))
    if "generate" in app.config:
        run(app.config["generate"], cwd=app.root)
    print(f"Build {current} -> {current + 1}. Commit and push, then ship.")


def archive(app):
    path = app.archive_path
    if path.exists():
        sys.exit(f"{path} exists already: this build was archived. Bump the build number for a new one.")
    path.parent.mkdir(parents=True, exist_ok=True)
    derived = Path(tempfile.gettempdir()) / "kaizosha-ship" / app.scheme
    run(["xcodebuild", "archive", *app.container, "-scheme", app.scheme, "-configuration", "Release",
         "-destination", "generic/platform=iOS", "-archivePath", str(path), "-derivedDataPath", str(derived),
         "-allowProvisioningUpdates"], cwd=app.root, log=f"{tempfile.gettempdir()}/kaizosha-ship-{app.scheme}-archive.log")
    built = next((path / "Products/Applications").glob("*.app"))
    info = plistlib.loads((built / "Info.plist").read_bytes())
    if (info["CFBundleShortVersionString"], info["CFBundleVersion"]) != (app.version, app.build):
        sys.exit(f"The archive is {info['CFBundleShortVersionString']} ({info['CFBundleVersion']}), "
                 f"not {app.version} ({app.build})")
    if "verify" in app.config:
        run([part.replace("{app}", str(built)) for part in app.config["verify"]], cwd=app.root)
    print(f"Archived {path}")


def upload(app):
    path = app.archive_path
    if not path.exists():
        sys.exit(f"No archive at {path}: run archive first.")
    folder = Path(tempfile.mkdtemp(prefix="kaizosha-ship-export-"))
    options = folder / "ExportOptions.plist"
    options.write_bytes(plistlib.dumps({
        "method": "app-store-connect",
        "destination": "upload",
        "teamID": app.team,
        "signingStyle": "automatic",
        # The number in the project is the number on TestFlight.
        "manageAppVersionAndBuildNumber": False,
        "uploadSymbols": True,
    }))
    log = f"{tempfile.gettempdir()}/kaizosha-ship-{app.scheme}-upload.log"
    output = run(["xcodebuild", "-exportArchive", "-archivePath", str(path), "-exportOptionsPlist", str(options),
                  "-exportPath", str(folder), "-allowProvisioningUpdates"], cwd=app.root, log=log)
    if "EXPORT SUCCEEDED" not in output and "Upload succeeded" not in output:
        sys.exit(f"The upload did not report success; see {log}")
    print(f"Uploaded {app.scheme} {app.version} ({app.build})")


def add_to_groups(build, groups, minutes=45):
    """Adds a build to TestFlight groups. For some minutes after a build is VALID, App Store Connect
    can answer 404 for it from the build's side, the group's side or both, at times for 25 minutes,
    so it asks from each in turn until one takes it."""
    deadline = time.time() + minutes * 60
    while True:
        answer = asc.call("POST", f"/v1/builds/{build}/relationships/betaGroups",
                          {"data": [{"type": "betaGroups", "id": group["id"]} for group in groups]})
        errors = answer.get("errors") or []
        if not errors:
            return
        if {e.get("status") for e in errors} == {"404"}:
            answers = [asc.call("POST", f"/v1/betaGroups/{group['id']}/relationships/builds",
                                {"data": [{"type": "builds", "id": build}]}) for group in groups]
            if not any("errors" in a for a in answers):
                return
            errors = [e for a in answers for e in a.get("errors", [])]
        detail = "; ".join(f"{e.get('status')} {e.get('detail', '')}".strip() for e in errors)
        if {e.get("status") for e in errors} != {"404"} or time.time() > deadline:
            sys.exit(f"Adding the build to its TestFlight groups: {detail}")
        print("TestFlight does not know the build yet; asking again in 30 seconds.", flush=True)
        time.sleep(30)


def testflight(app, minutes=45):
    deadline = time.time() + minutes * 60
    while True:
        builds = app.uploaded(app.build)
        state = builds[0]["attributes"]["processingState"] if builds else "NOT YET LISTED"
        print(f"Build {app.build}: {state}", flush=True)
        if state == "VALID":
            break
        if state in {"FAILED", "INVALID"}:
            sys.exit("App Store Connect could not process the build; its email says why.")
        if time.time() > deadline:
            sys.exit("Still processing; run testflight again later.")
        time.sleep(30)
    build = builds[0]["id"]

    notes = {"whatsNew": what_to_test(app)}
    existing = asc.data("GET", f"/v1/builds/{build}/betaBuildLocalizations")
    english = next((x for x in existing if x["attributes"]["locale"] == "en-US"), None)
    if english:
        asc.data("PATCH", f"/v1/betaBuildLocalizations/{english['id']}",
                 {"data": {"type": "betaBuildLocalizations", "id": english["id"], "attributes": notes}})
    else:
        asc.data("POST", "/v1/betaBuildLocalizations", {"data": {
            "type": "betaBuildLocalizations", "attributes": {"locale": "en-US", **notes},
            "relationships": {"build": {"data": {"type": "builds", "id": build}}}}})
    print("What to Test filled in")

    groups = asc.data("GET", f"/v1/apps/{app.app_id}/betaGroups?fields[betaGroups]=name,isInternalGroup&limit=200")
    names = app.config.get("groups")
    chosen = [g for g in groups if (g["attributes"]["name"] in names if names else g["attributes"]["isInternalGroup"])]
    if names and len(chosen) != len(names):
        sys.exit(f"TestFlight groups not found: {set(names) - {g['attributes']['name'] for g in chosen}}")
    if chosen:
        add_to_groups(build, chosen)
    for group in chosen:
        print(f"Added to {group['attributes']['name']}")

    versions = asc.data("GET", f"/v1/apps/{app.app_id}/appStoreVersions?filter[platform]=IOS"
                               f"&filter[versionString]={app.version}&fields[appStoreVersions]=versionString,appStoreState")
    editable = [v for v in versions if v["attributes"]["appStoreState"] in EDITABLE]
    if editable:
        asc.data("PATCH", f"/v1/appStoreVersions/{editable[0]['id']}/relationships/build",
                 {"data": {"type": "builds", "id": build}})
        print(f"Chosen as the build for App Store version {app.version} (not submitted for review)")
    else:
        print(f"No editable App Store version {app.version}; the build is on TestFlight only.")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("step", choices=["check", "bump", "archive", "upload", "testflight", "all"])
    parser.add_argument("--app", type=Path, default=Path.cwd(), help="the app's repository (default: here)")
    parser.add_argument("--allow-unpushed", action="store_true", help="check without asking for a pushed HEAD")
    arguments = parser.parse_args()
    app = App(arguments.app)
    if arguments.step == "check":
        check(app, arguments.allow_unpushed)
    elif arguments.step == "bump":
        bump(app)
    elif arguments.step == "archive":
        archive(app)
    elif arguments.step == "upload":
        upload(app)
    elif arguments.step == "testflight":
        testflight(app)
    else:
        check(app)
        archive(app)
        upload(app)
        testflight(app)


if __name__ == "__main__":
    main()
