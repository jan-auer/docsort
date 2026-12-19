#!/bin/bash
# PreToolUse hook for Bash: keeps hosted test runs behind scripts/xctest.sh and blocks screen capture.
# Checks each line and each command of a line (split at ; & |) on its own, so text that merely mentions
# xcodebuild elsewhere on the line is not caught.
command=$(/usr/bin/plutil -extract tool_input.command raw -o - - 2>/dev/null) || exit 0

while IFS= read -r segment; do
  # A segment that runs xcodebuild with the test action (test, or test-without-building).
  if [[ $segment =~ ^[[:space:]]*(env[[:space:]]+[^[:space:]]+[[:space:]]+)*(timeout[[:space:]]+[0-9]+[[:space:]]+)?(/usr/bin/)?xcodebuild[[:space:]] &&
    $segment =~ [[:space:]](test|test-without-building)([[:space:]]|$) ]]; then
    echo "Run hosted tests through scripts/xctest.sh (it takes the one-run-per-Mac lock): for example" \
      "scripts/xctest.sh -only-testing:DocsortTests" >&2
    exit 2
  fi
  if [[ $segment =~ ^[[:space:]]*(sudo[[:space:]]+)?(/usr/sbin/)?screencapture([[:space:]]|$) ]]; then
    echo "Nothing may capture the screen (decision agent-tooling)." >&2
    exit 2
  fi
done < <(printf '%s\n' "$command" | tr ';&|' '\n\n\n')
exit 0
