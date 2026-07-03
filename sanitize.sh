#!/bin/bash
# Usage: bash sanitize.sh auth.log

if [ "$#" -ne 1 ]; then
    echo "Usage: bash sanitize.sh auth.log" >&2
    exit 1
fi

LOG_FILE=$1
OUTPUT_FILE="clean_log.csv"

# doing all the cleanup in one sed run keeps it simple
# remove broken lines, hide exact admin/root usernames,
# and change pipe-separated rows into comma-separated rows
sed -E '
    /\[CORRUPT-DATA\]/d
    s/(user[[:space:]]*=[[:space:]]*)root([[:space:]]*([,|]|$))/\1SYS_ADMIN\2/g
    s/(user[[:space:]]*=[[:space:]]*)admin([[:space:]]*([,|]|$))/\1SYS_ADMIN\2/g
    s/\|/,/g
' "$LOG_FILE" > "$OUTPUT_FILE"

echo "Sanitization complete. Output saved to $OUTPUT_FILE"
