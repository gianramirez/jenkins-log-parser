# Jenkins/Jules Log Parser 🔍

**Stop drowning in 10,000-line build logs!** Extract the root cause, get suggested fixes, and fit errors in LLM context limits.

## The Problem

- ❌ Jenkins logs are 10,000+ lines
- ❌ Can't figure out why builds fail
- ❌ LLMs hit character limits
- ❌ Logs are full of noise
- ❌ Similar failures happened before but you don't remember

## The Solution

```bash
./parse-log.sh build-482.txt

OUTPUT:
🚨 BUILD FAILED - Build #482

━━━ ROOT CAUSE ━━━
💡 NULL POINTER
   • Null value accessed
   • Location: at UserService.validateEmail(UserService.java:78)
   • Check: Validate objects before use

━━━ KEY SNIPPETS (paste to LLM) ━━━
```
[50 lines that fit in context]
```

💡 This is ~50 lines that should fit in LLM context
```

## Features

✅ **Extracts root cause** from huge logs  
✅ **Suggests fixes** based on error patterns  
✅ **LLM-ready snippets** (50 lines, not 10,000)  
✅ **GAP/GAIA log integration** for bank-specific context  
✅ **Similar failure database** to learn from past mistakes  
✅ **Works with URLs or saved files**  

## Quick Start

### Installation

```bash
# Clone or download
git clone https://github.com/gianramirez/jenkins-log-parser.git
cd jenkins-log-parser
chmod +x parse-log.sh
```

### Basic Usage

```bash
# From URL
./parse-log.sh https://jenkins.yourbank.com/job/my-app/482/console

# From saved file
./parse-log.sh build-log.txt

# With GAP/GAIA context
./parse-log.sh build-log.txt --gap --gaia

# Save parsed output
./parse-log.sh https://jenkins.../482/console --save

# Compare with similar failures
./parse-log.sh build-log.txt --compare
```

## Configuration

Edit `parse-log.sh`:

```bash
# Jenkins (optional for URL fetching)
JENKINS_URL="https://jenkins.yourbank.com"
JENKINS_USER="your-username"
JENKINS_TOKEN="your-api-token"

# GAP logs (optional)
GAP_LOG_PATH="/path/to/gap/logs"

# GAIA logs (optional)
GAIA_LOG_PATH="/path/to/gaia/logs"
```

## Supported Error Patterns

The parser automatically detects and suggests fixes for:

### Memory Issues
```
💡 MEMORY ISSUE
   • OutOfMemoryError detected
   • Likely fix: Increase heap size (-Xmx)
   • Check: pom.xml or build.gradle memory settings
```

### Connection Problems
```
💡 CONNECTION ISSUE
   • Service not reachable
   • Check: Is the service running? Network/firewall?
   • Try: Restart dependent services
```

### Null Pointers
```
💡 NULL POINTER
   • Null value accessed
   • Location: at com.bank.UserService.validate(...)
   • Check: Validate objects before use
```

### Compilation Errors
```
💡 COMPILATION ERROR
   • Missing import or undefined variable
   • Symbol: EmailValidator
   • Check: Imports, typos, dependency versions
```

### Permission Issues
```
💡 PERMISSION ISSUE
   • File/directory access denied
   • Check: File permissions, ownership
   • Try: chmod +x or run as different user
```

### Test Failures
```
💡 TEST FAILURES
   Failed tests:
     UserRegistrationTest.testInvalidEmail
     UserRegistrationTest.testDuplicateEmail
```

## GAP/GAIA Integration

For bank-specific environments with GAP/GAIA logs:

```bash
# Configure paths
GAP_LOG_PATH="/opt/gap/logs"
GAIA_LOG_PATH="/opt/gaia/logs"

# Run with context
./parse-log.sh build-log.txt --gap --gaia
```

Output includes:
```
━━━ GAP LOGS ━━━
Recent GAP logs (last 60 min):

📄 gap-service-20260205.log
  ERROR: Connection timeout to database pool
  ERROR: Retry attempt 3/3 failed
```

## Similar Failures Database

Learn from past mistakes:

### 1. Save a failure pattern

After fixing a build:
```bash
./save-failure.sh

Build number: 482
Error signature: NullPointerException in UserService.validateEmail
How was it fixed?: Added null check before validation
PR link: https://bitbucket.../pull-requests/123
```

### 2. Compare future failures

```bash
./parse-log.sh build-log.txt --compare

━━━ SIMILAR PAST FAILURES ━━━
  • Build #482: 2026-02-01
    Fix: Added null check before validation
    PR: https://bitbucket.../pull-requests/123
```

## Windows Compatibility

Works on Windows (Git Bash/WSL):

```bash
# Git Bash
./parse-log.sh C:/Users/you/Downloads/build-log.txt

# WSL
./parse-log.sh /mnt/c/Users/you/Downloads/build-log.txt
```

## Integration Ideas

### IntelliJ External Tool

Add as external tool:

1. Settings → Tools → External Tools → Add
2. Program: `C:\path\to\bash.exe`
3. Arguments: `C:\path\to\parse-log.sh $FilePath$`
4. Working directory: `$ProjectFileDir$`

Now right-click any log file → External Tools → Parse Log

### Git Bash Alias

Add to `~/.bashrc`:

```bash
alias parselog='~/jenkins-log-parser/parse-log.sh'

# Usage:
parselog build-log.txt
```

### Teams Bot (Advanced)

Post parsed logs to Teams automatically:

```bash
#!/bin/bash
# teams-notify.sh
PARSED=$(./parse-log.sh "$1")
curl -H "Content-Type: application/json" \
  -d "{\"text\": \"$PARSED\"}" \
  https://outlook.office.com/webhook/YOUR_WEBHOOK_URL
```

## Example Output

```
🔍 ANALYZING BUILD LOG
════════════════════════════════════════════════

🚨 ERRORS FOUND
────────────────────────────────────────────────
Tests run: 45, Failures: 2, Errors: 0, Skipped: 0
[ERROR] UserRegistrationTest.testInvalidEmail
[ERROR] UserRegistrationTest.testDuplicateEmail

━━━ ROOT CAUSE ANALYSIS ━━━

💡 TEST FAILURES
   Failed tests:
     UserRegistrationTest.testInvalidEmail
     UserRegistrationTest.testDuplicateEmail

━━━ KEY SNIPPETS (paste to LLM if needed) ━━━

```
[INFO] Running UserRegistrationTest
[ERROR] testInvalidEmail: Expected 400 but got 500
[ERROR]   at UserRegistrationTest.java:45
[ERROR] testDuplicateEmail: Expected 409 but got 500
[ERROR]   at UserRegistrationTest.java:67
[INFO] Results: 45 tests, 2 failures
[ERROR] BUILD FAILURE
```

💡 This is ~50 lines that should fit in LLM context

════════════════════════════════════════════════
💡 QUICK ACTIONS:

  📋 Copy error snippet above and paste to ChatGPT/Claude
  🔍 Search Confluence for similar errors
  👥 Ask teammate who fixed similar issue before
  🔄 Re-run build

════════════════════════════════════════════════
```

## TODO (Setup Checklist)

- [ ] **Configure Jenkins URL** (if using URL fetching)
- [ ] **Optional: Set Jenkins API token** (if auth required)
- [ ] **Optional: Set GAP log path** (bank-specific)
- [ ] **Optional: Set GAIA log path** (bank-specific)
- [ ] **Test it:** `./parse-log.sh <your-log-file>`
- [ ] **Save first failure:** `./save-failure.sh`
- [ ] **Set up alias** or IntelliJ integration

## Tips

💡 **Save logs as .txt** when Jenkins fails (easier to parse)  
💡 **Use --compare** after you've saved a few failure patterns  
💡 **Check GAP/GAIA** for service-level context  
💡 **Share parsed output** with team instead of raw logs  

## Troubleshooting

### "Cannot fetch from URL"
- Check Jenkins auth (username + token)
- Verify URL format: `.../console` or `.../consoleText`
- Try saving log manually first

### "No errors found"
- Log might be incomplete (build still running?)
- Try searching for "FAIL" instead of "ERROR"
- Check if it's a success log

### Windows path issues
- Use forward slashes: `C:/path/to/file`
- Or use WSL paths: `/mnt/c/path/to/file`

## Contributing

PRs welcome! Ideas:

- More error pattern detection
- Better similarity matching algorithm
- Gradle-specific patterns
- Auto-suggest Confluence docs

## License

MIT

---

**Stop reading logs. Start fixing bugs.** 🐛➡️✅
