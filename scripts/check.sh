#!/bin/bash
# Runs every check a change must pass: lint, core tests, the app build and the app's unit tests.
# Stops at the first failure and shows its errors.
#
# Usage: scripts/check.sh
set -uo pipefail

cd "$(dirname "$0")/.."
mkdir -p .build/checks

# Runs a step quietly, logging to .build/checks/<name>.log; on failure prints the log's errors and exits.
step() {
  local name=$1
  shift
  local log=.build/checks/$name.log
  echo "== $name"
  if ! "$@" >"$log" 2>&1; then
    echo "$name failed. From $log:" >&2
    grep -E "error|✘|failed|warning:" "$log" | grep -v -E "DVTPlugIn|CoreDevice|CoreSimulator" | tail -30 >&2
    exit 1
  fi
}

step lint swift format lint --strict --recursive --parallel App AppTests UITests Packages
step core-tests swift test --package-path Packages/DocsortCore
grep -E "Test run with" .build/checks/core-tests.log
step build xcodebuild -project Docsort.xcodeproj -scheme Docsort -destination 'platform=macOS' \
  -derivedDataPath .build/xcode -quiet build

echo "== app-unit-tests"
scripts/xctest.sh -only-testing:DocsortTests || exit 1

echo "All checks passed."
