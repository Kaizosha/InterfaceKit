#!/bin/bash
# Runs the package's unit tests and the example app's UI tests on one simulator.
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: Scripts/verify.sh SIMULATOR_ID" >&2
  echo "Find one with: xcrun simctl list devices available" >&2
  exit 2
fi

cd "$(dirname "$0")/.."
evidence=$(mktemp -d "${TMPDIR:-/tmp}/kaizosha-interfacekit-verify.XXXXXX")
python3 Scripts/generate-example-project.py > /dev/null

run() {
  local name=$1
  shift
  if ! xcodebuild "$@" \
      -destination "platform=iOS Simulator,id=$SIMULATOR" \
      -derivedDataPath "$evidence/$name-build" \
      -resultBundlePath "$evidence/$name.xcresult" \
      test > "$evidence/$name.log" 2>&1; then
    echo "$name tests failed. Log: $evidence/$name.log" >&2
    grep -E "error:|failed|recorded an issue" "$evidence/$name.log" | head -20 >&2 || true
    exit 1
  fi
}

SIMULATOR=$1
run package -scheme KaizoshaInterfaceKit
# The UI test runner must be signed, so signing stays on (it is ad hoc on a simulator).
run example -project Example/InterfaceKit.xcodeproj -scheme InterfaceKit \
  -parallel-testing-enabled NO -test-timeouts-enabled YES -default-test-execution-time-allowance 120
echo "Package and example tests passed. Results and screenshots: $evidence"
