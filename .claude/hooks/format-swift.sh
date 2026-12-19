#!/bin/bash
# PostToolUse hook for Edit and Write: formats the edited Swift file with Xcode's swift format.
# If formatting fails (usually a syntax error), exits 2 so Claude sees swift format's message: for PostToolUse,
# stderr reaches Claude only with exit code 2; the edit itself has already happened.
file=$(/usr/bin/plutil -extract tool_input.file_path raw -o - - 2>/dev/null) || exit 0
[[ $file == *.swift && -f $file ]] || exit 0
if ! output=$(swift format --in-place "$file" 2>&1); then
  echo "swift format could not format $file:" >&2
  echo "$output" >&2
  exit 2
fi
exit 0
