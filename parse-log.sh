#!/bin/bash
# Jenkins/Jules Log Parser - Extract root cause from huge build logs
# Supports: URL fetching, local file, and GAP/GAIA context

set -e

# ============================================
# CONFIGURATION
# ============================================

JENKINS_URL="[https://jenkins.yourbank.com]"
JENKINS_USER="[your-username]"
JENKINS_TOKEN="[your-api-token]"  # Optional if SSO works

GAP_LOG_PATH="[/path/to/gap/logs]"  # Optional
GAIA_LOG_PATH="[/path/to/gaia/logs]"  # Optional

OUTPUT_DIR="./parsed-logs"
SIMILAR_FAILURES_DB="./failures-db.json"

# ============================================
# USAGE
# ============================================

if [[ $# -lt 1 ]]; then
    cat << 'EOF'
Usage: ./parse-log.sh <source> [options]

Sources:
  URL:   ./parse-log.sh https://jenkins.../job/123/console
  File:  ./parse-log.sh build-log.txt
  Build: ./parse-log.sh 482  (if JENKINS_JOB_NAME is set)

Options:
  --gap     Also check GAP logs
  --gaia    Also check GAIA logs
  --save    Save parsed output to file
  --compare Compare with similar past failures

Examples:
  ./parse-log.sh https://jenkins.../482/console
  ./parse-log.sh build-482.txt --gap --save
  ./parse-log.sh 482 --compare

EOF
    exit 1
fi

SOURCE="$1"
CHECK_GAP=false
CHECK_GAIA=false
SAVE_OUTPUT=false
COMPARE_FAILURES=false

shift
while [[ $# -gt 0 ]]; do
    case $1 in
        --gap) CHECK_GAP=true ;;
        --gaia) CHECK_GAIA=true ;;
        --save) SAVE_OUTPUT=true ;;
        --compare) COMPARE_FAILURES=true ;;
        *) echo "Unknown option: $1"; exit 1 ;;
    esac
    shift
done

mkdir -p "$OUTPUT_DIR"

# ============================================
# FETCH LOG
# ============================================

LOG_FILE="/tmp/jenkins-log-$$.txt"

if [[ "$SOURCE" =~ ^https?:// ]]; then
    echo "📥 Fetching log from URL..."
    if [[ "$JENKINS_USER" != "[your-username]" && -n "$JENKINS_TOKEN" ]]; then
        curl -s -u "$JENKINS_USER:$JENKINS_TOKEN" "$SOURCE" > "$LOG_FILE"
    else
        curl -s "$SOURCE" > "$LOG_FILE"
    fi
elif [[ -f "$SOURCE" ]]; then
    echo "📁 Reading local file..."
    cp "$SOURCE" "$LOG_FILE"
elif [[ "$SOURCE" =~ ^[0-9]+$ ]] && [[ -n "$JENKINS_JOB_NAME" ]]; then
    echo "📥 Fetching build #$SOURCE from Jenkins..."
    BUILD_URL="$JENKINS_URL/job/$JENKINS_JOB_NAME/$SOURCE/consoleText"
    curl -s -u "$JENKINS_USER:$JENKINS_TOKEN" "$BUILD_URL" > "$LOG_FILE"
else
    echo "❌ Error: Invalid source: $SOURCE"
    exit 1
fi

LINES=$(wc -l < "$LOG_FILE")
echo "✅ Fetched $LINES lines"
echo ""

# ============================================
# PARSE LOG
# ============================================

echo "🔍 ANALYZING BUILD LOG"
echo "════════════════════════════════════════════════"
echo ""

# Detect build status
if grep -qi "BUILD SUCCESS" "$LOG_FILE"; then
    echo "✅ BUILD SUCCEEDED"
    exit 0
fi

if ! grep -qi "BUILD FAILURE\|FAILED\|ERROR" "$LOG_FILE"; then
    echo "⚠️  Could not determine build status"
fi

# Extract errors (multiple patterns for Java/Maven/Gradle builds)
echo "🚨 ERRORS FOUND"
echo "────────────────────────────────────────────────"

# Test failures
grep -A 5 "Tests run:" "$LOG_FILE" | grep "Failures: [1-9]\|Errors: [1-9]" | head -5

# Compilation errors
grep -B 2 -A 3 "compilation error\|cannot find symbol" "$LOG_FILE" | head -20

# Runtime errors
grep -B 1 -A 5 "Exception\|Error:" "$LOG_FILE" | grep -v "^\-\-$" | head -30

echo ""

# ============================================
# ROOT CAUSE ANALYSIS
# ============================================

echo "━━━ ROOT CAUSE ANALYSIS ━━━"
echo ""

# Common failure patterns
if grep -q "OutOfMemoryError" "$LOG_FILE"; then
    echo "💡 MEMORY ISSUE"
    echo "   • OutOfMemoryError detected"
    echo "   • Likely fix: Increase heap size (-Xmx)"
    echo "   • Check: pom.xml or build.gradle memory settings"
    echo ""
fi

if grep -q "Connection refused\|ConnectException" "$LOG_FILE"; then
    echo "💡 CONNECTION ISSUE"
    echo "   • Service not reachable"
    echo "   • Check: Is the service running? Network/firewall?"
    echo "   • Try: Restart dependent services"
    echo ""
fi

if grep -q "NullPointerException" "$LOG_FILE"; then
    echo "💡 NULL POINTER"
    LOCATION=$(grep -B 5 "NullPointerException" "$LOG_FILE" | grep "at " | head -1 | sed 's/^[[:space:]]*//')
    echo "   • Null value accessed"
    echo "   • Location: $LOCATION"
    echo "   • Check: Validate objects before use"
    echo ""
fi

if grep -q "cannot find symbol" "$LOG_FILE"; then
    echo "💡 COMPILATION ERROR"
    SYMBOL=$(grep "cannot find symbol" "$LOG_FILE" | head -1 | grep -oP "symbol:\s+\K\S+")
    echo "   • Missing import or undefined variable"
    echo "   • Symbol: $SYMBOL"
    echo "   • Check: Imports, typos, dependency versions"
    echo ""
fi

if grep -q "Permission denied\|Access denied" "$LOG_FILE"; then
    echo "💡 PERMISSION ISSUE"
    echo "   • File/directory access denied"
    echo "   • Check: File permissions, ownership"
    echo "   • Try: chmod +x or run as different user"
    echo ""
fi

# Test-specific failures
if grep -q "Tests run.*Failures: [1-9]" "$LOG_FILE"; then
    echo "💡 TEST FAILURES"
    FAILED_TESTS=$(grep -A 10 "Failed tests:" "$LOG_FILE" | grep "  " | head -5)
    if [[ -n "$FAILED_TESTS" ]]; then
        echo "   Failed tests:"
        echo "$FAILED_TESTS" | sed 's/^/     /'
    fi
    echo ""
fi

# ============================================
# EXTRACT KEY SNIPPETS (for LLM)
# ============================================

echo "━━━ KEY SNIPPETS (paste to LLM if needed) ━━━"
echo ""
echo "\`\`\`"

# Get last 50 lines before failure
if grep -n "BUILD FAILURE" "$LOG_FILE" > /dev/null; then
    LINE_NUM=$(grep -n "BUILD FAILURE" "$LOG_FILE" | head -1 | cut -d: -f1)
    START=$((LINE_NUM - 50))
    [[ $START -lt 1 ]] && START=1
    sed -n "${START},${LINE_NUM}p" "$LOG_FILE"
else
    # Just get errors and 10 lines around them
    grep -B 10 -A 10 "ERROR\|FAILED\|Exception" "$LOG_FILE" | tail -50
fi

echo "\`\`\`"
echo ""
echo "💡 This is ~50 lines that should fit in LLM context"
echo ""

# ============================================
# GAP/GAIA LOGS (if enabled)
# ============================================

if [[ "$CHECK_GAP" == "true" && -d "$GAP_LOG_PATH" ]]; then
    echo "━━━ GAP LOGS ━━━"
    echo ""
    
    # Find recent GAP logs
    RECENT_GAP=$(find "$GAP_LOG_PATH" -type f -mmin -60 | head -5)
    
    if [[ -n "$RECENT_GAP" ]]; then
        echo "Recent GAP logs (last 60 min):"
        echo "$RECENT_GAP" | while read gap_file; do
            echo ""
            echo "📄 $(basename "$gap_file")"
            # Extract errors from GAP log
            grep -i "error\|exception\|failed" "$gap_file" | tail -10
        done
    else
        echo "No recent GAP logs found"
    fi
    echo ""
fi

if [[ "$CHECK_GAIA" == "true" && -d "$GAIA_LOG_PATH" ]]; then
    echo "━━━ GAIA LOGS ━━━"
    echo ""
    
    RECENT_GAIA=$(find "$GAIA_LOG_PATH" -type f -mmin -60 | head -5)
    
    if [[ -n "$RECENT_GAIA" ]]; then
        echo "Recent GAIA logs (last 60 min):"
        echo "$RECENT_GAIA" | while read gaia_file; do
            echo ""
            echo "📄 $(basename "$gaia_file")"
            grep -i "error\|exception\|failed" "$gaia_file" | tail -10
        done
    else
        echo "No recent GAIA logs found"
    fi
    echo ""
fi

# ============================================
# SIMILAR PAST FAILURES
# ============================================

if [[ "$COMPARE_FAILURES" == "true" && -f "$SIMILAR_FAILURES_DB" ]]; then
    echo "━━━ SIMILAR PAST FAILURES ━━━"
    echo ""
    
    # Extract error signature
    ERROR_SIG=$(grep -i "error\|failed\|exception" "$LOG_FILE" | head -1)
    
    # Simple similarity check (in production, use better matching)
    if [[ -n "$ERROR_SIG" ]]; then
        echo "Searching for: $ERROR_SIG"
        echo ""
        
        # Check database for similar errors
        SIMILAR=$(jq -r --arg sig "$ERROR_SIG" '
            .failures[] | 
            select(.signature | contains($sig[0:30])) | 
            "  • Build #\(.build_number): \(.date)\n    Fix: \(.resolution)\n    PR: \(.pr_link)\n"
        ' "$SIMILAR_FAILURES_DB" 2>/dev/null | head -10)
        
        if [[ -n "$SIMILAR" ]]; then
            echo "$SIMILAR"
        else
            echo "No similar failures found in database"
        fi
    fi
    echo ""
fi

# ============================================
# SAVE OUTPUT
# ============================================

if [[ "$SAVE_OUTPUT" == "true" ]]; then
    TIMESTAMP=$(date +%Y%m%d-%H%M%S)
    OUTPUT_FILE="$OUTPUT_DIR/parsed-$TIMESTAMP.txt"
    
    # Re-run analysis to file
    "$0" "$SOURCE" > "$OUTPUT_FILE" 2>&1
    
    echo "💾 Saved to: $OUTPUT_FILE"
    echo ""
fi

# ============================================
# QUICK ACTIONS
# ============================================

echo "════════════════════════════════════════════════"
echo "💡 QUICK ACTIONS:"
echo ""
echo "  📋 Copy error snippet above and paste to ChatGPT/Claude"
echo "  🔍 Search Confluence for similar errors"
echo "  👥 Ask teammate who fixed similar issue before"
echo "  🔄 Re-run build: (command depends on your setup)"
echo ""
echo "════════════════════════════════════════════════"

# Cleanup
rm -f "$LOG_FILE"
