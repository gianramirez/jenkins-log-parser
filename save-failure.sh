#!/bin/bash
# Save failure pattern to database for future comparison

set -e

DB_FILE="./failures-db.json"

if [[ ! -f "$DB_FILE" ]]; then
    echo '{"failures": []}' > "$DB_FILE"
fi

echo "💾 Save Failure Pattern"
echo ""

read -p "Build number: " BUILD_NUM
read -p "Error signature (short description): " ERROR_SIG
read -p "How was it fixed?: " RESOLUTION
read -p "PR link (optional): " PR_LINK

# Add to database
ENTRY=$(jq -n \
    --arg build "$BUILD_NUM" \
    --arg sig "$ERROR_SIG" \
    --arg res "$RESOLUTION" \
    --arg pr "$PR_LINK" \
    --arg date "$(date -Iseconds)" \
    '{
        build_number: $build,
        signature: $sig,
        resolution: $res,
        pr_link: $pr,
        date: $date
    }')

jq ".failures += [$ENTRY]" "$DB_FILE" > "$DB_FILE.tmp" && mv "$DB_FILE.tmp" "$DB_FILE"

echo ""
echo "✅ Saved! This will help with future similar failures."
