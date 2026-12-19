#!/bin/bash
# PostToolUse hook for Edit and Write: formats the edited Swift file with Xcode's swift format.
file=$(/usr/bin/plutil -extract tool_input.file_path raw -o - - 2>/dev/null) || exit 0
[[ $file == *.swift && -f $file ]] || exit 0
swift format --in-place "$file" >&2 2>&1 || true
exit 0
