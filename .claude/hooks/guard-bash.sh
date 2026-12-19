#!/bin/bash
# PreToolUse hook for Bash: stops a command that runs `xcodebuild test` (or test-without-building) itself and says
# to use scripts/xctest.sh instead. The deny rules in .claude/settings.json are what keep such runs out, in every
# form; this hook runs before them only to add that hint, so it can afford to miss cases. It must not stop commands
# that merely mention xcodebuild, so it reads only the command's first line, with quoted text removed: later lines may
# be a heredoc or a multi-line string (a commit body). A quote still open at the end of the line starts such a string,
# so the rest of the line goes too. Each command of what remains (split at ; & | and parentheses) is checked on its
# own.
command=$(/usr/bin/plutil -extract tool_input.command raw -o - - 2>/dev/null) || exit 0
first_line=${command%%$'\n'*}
unquoted=$(sed -E "s/'[^']*'//g; s/\"[^\"]*\"//g; s/['\"].*$//" <<<"$first_line")

# Optional prefixes (VAR=value, env, time, nice, nohup, timeout <duration>), then xcodebuild (optionally through
# xcrun or by path) with the test action anywhere among its arguments.
prefixes='([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+|(env|time|nice|nohup)[[:space:]]+|timeout[[:space:]]+[^[:space:]]+[[:space:]]+)*'
test_run="^[[:space:]]*${prefixes}(xcrun[[:space:]]+)?(/usr/bin/)?xcodebuild([[:space:]]+[^[:space:]]+)*[[:space:]]+(test|test-without-building)([[:space:]]|$)"

while IFS= read -r segment; do
  if [[ $segment =~ $test_run ]]; then
    echo "Run hosted tests through scripts/xctest.sh (it takes the one-run-per-Mac lock): for example" \
      "scripts/xctest.sh -only-testing:DocsortTests" >&2
    exit 2
  fi
done < <(printf '%s\n' "$unquoted" | tr ';&|()' '\n\n\n\n\n')
exit 0
