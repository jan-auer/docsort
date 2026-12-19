#!/bin/bash
# Runs `xcodebuild test` for the Docsort scheme, one run per Mac at a time, and prints a pass/fail summary.
#
# Usage: scripts/xctest.sh [xcodebuild test options, e.g. -only-testing:DocsortTests]
#
# Every hosted test run on this Mac shares one testmanagerd and the bundle ID org.jauer.Docsort, so parallel runs
# (from other worktrees or sessions) hang. This script waits for a lock in /tmp, which it frees on exit; a lock left
# by a process that no longer exists is taken over. After 30 minutes of waiting it gives up and names the holder.
set -uo pipefail

cd "$(dirname "$0")/.."

lock=/tmp/docsort-xctest.lock
lock_wait_limit=1800
waited=no
until mkdir "$lock" 2>/dev/null; do
  holder=$(cat "$lock/pid" 2>/dev/null || true)
  if [[ -n "$holder" ]] && ! kill -0 "$holder" 2>/dev/null; then
    echo "Taking over the test lock from process $holder, which no longer runs." >&2
    rm -rf "$lock"
    continue
  fi
  if ((SECONDS >= lock_wait_limit)); then
    if [[ -n "$holder" ]]; then
      echo "Gave up after $((lock_wait_limit / 60)) minutes: process $holder still holds the test lock $lock:" >&2
      ps -o pid=,etime=,command= -p "$holder" >&2
    else
      echo "Gave up after $((lock_wait_limit / 60)) minutes: the test lock $lock records no process." \
        "If no test run is going on, remove it." >&2
    fi
    exit 1
  fi
  if [[ $waited == no ]]; then
    echo "Waiting for another test run (process ${holder:-unknown}) to finish…" >&2
    waited=yes
  fi
  sleep 10
done
echo $$ >"$lock/pid"
trap 'rm -rf "$lock"' EXIT

if pgrep -fl 'Docsort.app/Contents/MacOS/Docsort' >/dev/null; then
  echo "Warning: a Docsort app is running; the test host may hang until it quits (see docs/testing.md):" >&2
  pgrep -fl 'Docsort.app/Contents/MacOS/Docsort' >&2
fi

result_bundle=.build/xcode/TestResults/$(date +%Y%m%d-%H%M%S).xcresult
log_file=.build/xcode/TestResults/last-run.log
mkdir -p .build/xcode/TestResults

xcodebuild -project Docsort.xcodeproj -scheme Docsort -destination 'platform=macOS' \
  -derivedDataPath .build/xcode -resultBundlePath "$result_bundle" -quiet test "$@" >"$log_file" 2>&1
status=$?

summary=$(xcrun xcresulttool get test-results summary --path "$result_bundle" 2>/dev/null)
if [[ -n "$summary" ]]; then
  /usr/bin/python3 - "$summary" <<'PYTHON'
import json, sys
summary = json.loads(sys.argv[1])
print(f"Tests: {summary.get('result')} — {summary.get('passedTests', 0)} passed, "
      f"{summary.get('failedTests', 0)} failed, {summary.get('skippedTests', 0)} skipped")
for failure in summary.get("testFailures", []):
    print(f"  FAILED {failure.get('testIdentifierString', failure.get('testName'))}: {failure.get('failureText')}")
PYTHON
else
  echo "No test results were produced."
fi
if [[ $status -ne 0 ]]; then
  echo "xcodebuild exited with $status. Errors from $log_file:"
  grep -E "error:|\*\* TEST" "$log_file" | grep -v DVTPlugIn | tail -20
fi
exit $status
