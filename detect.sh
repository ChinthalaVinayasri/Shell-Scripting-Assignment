#!/bin/bash
# Usage: bash detect.sh clean_log.csv whitelist.txt firewall_rules.sh

if [ "$#" -ne 3 ]; then
    echo "Usage: bash detect.sh clean_log.csv whitelist.txt firewall_rules.sh" >&2
    exit 1
fi

CLEAN_LOG=$1
WHITELIST=$2
OUTPUT_FILE=$3

# start with an empty file so old rules do not stay there
> "$OUTPUT_FILE"

# remove spaces/newlines so IP matching works even if formatting is messy
normalize_ip() {
    printf '%s' "$1" | tr -d '[:space:]\r'
}

# awk counts failed attempts for each IP
# I also keep the first time each IP showed up so the output order stays stable
while read -r _order count ip_address; do
    suspect_ip=$(normalize_ip "$ip_address")
    [ -z "$suspect_ip" ] && continue

    # assume not trusted unless it is found in whitelist.txt
    in_whitelist=0

    # checking whitelist manually here instead of using grep
    while IFS= read -r wl_ip || [ -n "$wl_ip" ]; do
        wl_ip=$(normalize_ip "$wl_ip")
        [ -z "$wl_ip" ] && continue

        if [ "$suspect_ip" = "$wl_ip" ]; then
            in_whitelist=1
            break
        fi
    done < "$WHITELIST"

    # only block it if it crossed the limit and is not whitelisted
    if [ $in_whitelist -eq 0 ]; then
        echo "iptables -A INPUT -s $suspect_ip -j DROP # Blocked after $count failed attempts" >> "$OUTPUT_FILE"
    fi
done < <(
    awk -F',' '
        function trim(value) {
            gsub(/^[[:space:]]+|[[:space:]]+$/, "", value)
            return value
        }
        function squash_spaces(value) {
            gsub(/[[:space:]]/, "", value)
            return value
        }
        /Failed password/ {
            ip = ""
            for (i = 1; i <= NF; i++) {
                field = trim($i)
                if (field ~ /^ip[[:space:]]*=/) {
                    sub(/^ip[[:space:]]*=[[:space:]]*/, "", field)
                    ip = squash_spaces(field)
                    break
                }
            }

            if (ip != "") {
                attempts[ip]++
                if (!(ip in first_seen)) {
                    first_seen[ip] = ++order
                }
            }
        }
        END {
            for (ip in attempts) {
                if (attempts[ip] > 10) {
                    printf "%d %d %s\n", first_seen[ip], attempts[ip], ip
                }
            }
        }
    ' "$CLEAN_LOG" | sort -n
)

echo "Detection complete. Rules written to $OUTPUT_FILE"
