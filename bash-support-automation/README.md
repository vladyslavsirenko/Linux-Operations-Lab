# Bash Support Automation ⚙️🐧

## 1. Scenario
- **Lab Environment:** Ubuntu Linux VM (VirtualBox), GNU Bash.

> Instead of manually scrolling through raw application logs and checking server resources or URLs by hand during an incident, **I automated L1/L2 log triage and host/endpoint health checks with Bash.**

**Goal for this lab:**
- Validate script inputs before processing so missing arguments or bad paths fail cleanly with a non-zero exit code.
- Count total `ERROR` and `WARN` events in an application log.
- Rank recurring `service + error code` pairs by frequency to isolate the primary failure quickly.
- Check root disk (`/`) and memory usage against warning thresholds (`80%` and `85%`).
- Loop through a list of HTTP endpoints with `curl`, log status codes, and exit with code `1` if any check fails.
- Export dated plain-text reports ready to attach to an incident ticket or L2/L3 escalation.

*Date of Lab: 12-13 December 2026*

---

### 📂 Lab Setup & Input Data

**Linux Environment:**
- **Host:** Ubuntu Linux VM (`VirtualBox` + Guest Additions shared folder for host transfer)
- **Scripts Folder:** `~/Linux-Operations-Lab/bash-support-automation/scripts-and-data`
- **Dependencies:** Installed `curl` via `sudo apt update && sudo apt install -y curl` (not pre-installed on this Ubuntu image)
- **Permissions:** Executable bit set via `chmod +x 1-log-triage.sh 2-host-health-check.sh`

**Sample Application Log Format (`sample_app.log`, 12 entries):**
| Column | Field | Example Value |
| :--- | :--- | :--- |
| `$1` | Date | `2026-12-12` |
| `$2` | Timestamp | `08:02:45` |
| `$3` | Severity Level | **ERROR** / **WARN** / **INFO** |
| `$4` | Service Name | `payment-api`, `db-connector`, `auth-service`, `api-gateway` |
| `$5` | Error / Status Code | `HTTP_502`, `DB_TIMEOUT`, `HTTP_504`, `OAUTH_INVALID_TOKEN` |

*Each log entry is space-delimited, so the script extracts columns `$4` (service) and `$5` (error code) directly with `awk`.*

**Target Endpoints List (`endpoints.txt`, 3 entries):**
```text
[https://example.com](https://example.com)
[https://example.com/missing-endpoint](https://example.com/missing-endpoint)
[http://127.0.0.1:9999](http://127.0.0.1:9999)
```

*Created directly in Ubuntu with `nano` to avoid Windows `CRLF` line endings. Covers a working URL (`200`) alongside two failure cases: a missing path (`404`) and a closed local port (`000`).*

---

### 🎯 Scripts & Test Results

| Script | Support Task | Input | What it does |
| :--- | :--- | :--- | :--- |
| `1-log-triage.sh` | **Incident Log Triage** | `<path_to_log_file>` | Validates input file, counts `ERROR`/`WARN` lines, ranks top recurring errors, exports `triage_report_YYYY-MM-DD.txt` |
| `2-host-health-check.sh` | **Host & Endpoint Health Check** | `<endpoints_file>` | Checks `/` disk and RAM against thresholds, tests URLs with `curl`, exports `health_report_YYYY-MM-DD.txt`, exits `1` on any failure |

---

**1. Incident Log Triage (`1-log-triage.sh`)**

![Log triage script output](01-log-triage-output.png)

Takes a log file path as `$1` and runs two guard clauses before touching any data: checks whether an argument was supplied (`-z "$LOG_FILE"`) and whether the target file exists (`! -f "$LOG_FILE"`). If both pass, it counts `ERROR` and `WARN` lines with `grep -c`, builds a ranked error breakdown via a Unix text pipeline (`grep | awk | sort | uniq -c | sort -nr`), and writes the summary to `triage_report_YYYY-MM-DD.txt`.

! Invalid invocations stop immediately with `exit 1` instead of writing empty or misleading reports.

```bash
./1-log-triage.sh
./1-log-triage.sh missing.log
echo $?
./1-log-triage.sh sample_app.log
echo $?
```

**Console output and exit code verification:**

```text
[ERROR] Usage: ./1-log-triage.sh <path_to_log_file>
[ERROR] File 'missing.log' not found.
1
[OK] Analyzed 'sample_app.log'. Exported report to 'triage_report_2026-12-12.txt'.
=== LOG Triage Report (2026-12-12) ===
Source file: sample_app.log
Total ERRORS: 7 | Total WARNS: 2
--- Top Errors (Count | Service | Error Code) ---
      3 payment-api HTTP_502
      2 db-connector DB_TIMEOUT
      1 payment-api HTTP_504
      1 auth-service OAUTH_INVALID_TOKEN
0
```

All 7 errors and 2 warnings were parsed accurately, immediately surfacing `payment-api HTTP_502` (3 occurrences) and `db-connector DB_TIMEOUT` (2 occurrences) as the top incident drivers.

---

**2. Host & Endpoint Health Check (`2-host-health-check.sh`)**

![Host health check script output](02-host-health-check-output.png)

Takes an endpoints file as `$1` and runs the same input checks (`-z "$ENDPOINTS_FILE"` and `! -f "$ENDPOINTS_FILE"`). After that, it gets root disk usage from `df -P /` (stripping `%` with `tr -d '%'` so Bash can compare integers) and calculates RAM usage from `free` with `awk`. Both values are checked against thresholds (`80%` disk, `85%` RAM). Next, a `while IFS= read -r` loop reads each URL from the file, skips blank lines, and runs `curl` with a 5-second timeout (`--max-time 5`) to capture only the HTTP status code. Any threshold warning or non-`200` response increments `FAIL_COUNT`.

! If `FAIL_COUNT` is above `0`, the script finishes with `exit 1` so `cron` or a monitoring check can catch the problem.

```bash
./2-host-health-check.sh
./2-host-health-check.sh fake.txt
echo $?
./2-host-health-check.sh endpoints.txt
echo $?
```

**Console output and exit code verification:**

```text
[ERROR] Usage: ./2-host-health-check.sh <endpoints_file>
[ERROR] File 'fake.txt' not found.
1
=== Host & Endpoint Health Check (2026-12-13) ===
[OK] Disk usage (/): 24% (threshold: 80%)
[OK] Memory usage: 21% (threshold: 85%)
--- Checking Endpoints from 'endpoints.txt' ---
[OK]   HTTP 200 | [https://example.com](https://example.com)
[FAIL] HTTP 404 | [https://example.com/missing-endpoint](https://example.com/missing-endpoint)
[FAIL] HTTP 000 | [http://127.0.0.1:9999](http://127.0.0.1:9999)
[WARN] Health check finished with 2 failed check(s). Report saved to 'health_report_2026-12-13.txt'.
1
```

Disk (`24%`) and memory (`21%`) stayed below their warning limits. `example.com` returned `200`, the missing path returned `404`, and `127.0.0.1:9999` returned `000` because nothing listens on that port. With 2 failed checks, `echo $?` returned `1`.  

---  

### ⚠️ What Could Go Wrong  - **Windows line endings (`CRLF`) and missing trailing newline:**  

> During setup I created `sample_app.log` in Windows Notepad and copied it into Ubuntu through a shared folder. 

The file arrived with `CRLF` line endings and no trailing newline, so `wc -l` reported `11` lines instead of `12`.  Stripping `\r` with `sed -i 's/\r$//'` and appending a final newline fixed the file, though logs pulled from mixed Windows/Linux hosts can still break text pipelines if line endings are not normalized first.

- **Rigid column positions in `awk`:**

> The aggregation pipeline pulls `$4` and `$5` assuming every line keeps the same single-space column layout.

If a service adds an extra field (like a request ID before the service name) or switches to JSON logging, `$4` and `$5` will grab the wrong tokens and corrupt the ranking.

- **Broad keyword matching with `grep`:**

> `grep -c "ERROR"` counts any line containing the word `ERROR` anywhere in the text, not strictly in the severity column (`$3`).

An `INFO` line with text like `Recovered from previous ERROR` would inflate the error count. Filtering specifically on `$3 == "ERROR"` with `awk` would prevent false positives.

- **Strict `HTTP 200` check without redirect handling:**

> `2-host-health-check.sh` only marks `HTTP_CODE -eq 200` as `[OK]` and does not pass `-L` to `curl`.

Live services often return `301` or `302` redirects (like `http://` redirecting to `https://`), which this script marks as `[FAIL]`. Adding `-L` to follow redirects or accepting `200`-`399` status codes would avoid false alerts.

- **Missing `curl` on minimal Linux hosts:**

> On a fresh Ubuntu VM, `curl` was not installed by default (`Command 'curl' not found`).

If the script runs on a stripped-down server without `curl`, endpoint checks will fail with a missing command error. Adding a `command -v curl` check at the top would catch missing tools before the loop starts.

- **Same-day report overwrite:**

> Both report filenames use only the date (`triage_report_YYYY-MM-DD.txt` and `health_report_YYYY-MM-DD.txt`) and start with `>`, which overwrites any existing file with the same name.

Running a script twice during the same shift replaces the earlier snapshot. Including hours and minutes (`%Y-%m-%d_%H-%M-%S`) would preserve every report for the incident timeline.

---

## 💡 What I learned:

Switching from PowerShell on Windows Server to Bash on Ubuntu showed **how unforgiving shell syntax is and how cleanly small Unix tools snap together once the formatting is right.**

### Shebang, file permissions, and Bash `if` syntax.

Linux does not run a `.sh` file just because of its extension — it needs the executable bit (`chmod +x`) and an exact shebang (`#!/usr/bin/env bash`) on line 1. A single typo in the path (`/user/` instead of `/usr/`) or writing `#1` instead of `#!` stops the interpreter from loading.

I also learned that Bash `if` conditions require square brackets with mandatory spaces (`if [ -z "$LOG_FILE" ]; then`) rather than parentheses, and that missing `$` before a variable name (`'LOG_FILE'` instead of `'$LOG_FILE'`) prints the literal text instead of its value ([GNU Bash Reference Manual](https://www.gnu.org/software/bash/manual/bash.html)).  ### Validate inputs and verify exit codes (`$?`).

Checking for missing arguments (`-z`) and missing files (`! -f`) at the top of the script keeps failures predictable. Testing `echo $?` right after each run confirmed `1` on errors and `0` on success — and also showed me that `$?` always reflects the *immediately preceding* command (a mistyped command returns `127` for "command not found").

### Text pipelines (`|`) vs PowerShell object pipelines.

In PowerShell, pipelines pass structured objects between cmdlets. In Linux, each tool processes plain text streams and does one job well:
- [grep](https://man7.org/linux/man-pages/man1/grep.1.html) filters down to `ERROR` lines.
- [awk](https://www.gnu.org/software/gawk/manual/gawk.html) extracts only columns `$4` and `$5` (catching an extra stray `}` outside the single quotes taught me how strictly `awk` parses its program block vs filenames).
- [sort](https://man7.org/linux/man-pages/man1/sort.1.html) groups identical lines next to each other because [uniq](https://man7.org/linux/man-pages/man1/uniq.1.html) (`uniq -c`) only counts adjacent duplicates.
- `sort -nr` sorts numerically in reverse so the loudest error sits at the top.

### Numeric checks, `awk printf`, and `curl` loops.

Writing `2-host-health-check.sh` added host monitoring and HTTP checks on top of basic text parsing:
- [df](https://man7.org/linux/man-pages/man1/df.1.html) (`df -P /`) returns disk usage with a `%` sign (`24%`), so `tr -d '%'` has to strip it before `[ "$DISK_USAGE" -ge "$DISK_THRESHOLD" ]` can compare integers. Missing `$` before `DISK_USAGE` threw `integer expected`.

- Small typos in `if/else` and `awk` break the run right away. Placing `fi` directly under `else` before the `echo` line caused `syntax error near unexpected token 'fi'`. Missing a comma in `free | awk 'NR==2 {printf "%.0f", $3/$2 * 100}'` glued the format string and `21.2084` together (`not enough arguments passed to printf`).

- Reading `endpoints.txt` line by line with `while IFS= read -r URL` and calling [curl](https://curl.se/docs/manpage.html) with `-s -o /dev/null -w "%{http_code}" --max-time 5` drops the HTML body, outputs only the 3-digit HTTP code (`000` when a port is closed), and stops a slow host from hanging the script.

- Returning `exit 1` whenever `FAIL_COUNT -gt 0` lets `cron` or a monitoring runner detect failed health checks by exit code alone.

### Redirection (`>` vs `>>`) and cross-OS file hygiene.

Using `>` initializes a clean report file while `>>` appends subsequent lines and pipeline output without wiping the header. Testing a file created on Windows also reinforced checking `file <filename>` and converting `CRLF` to `LF` before running Linux utilities against external files.

### Main takeaway.
Even short Bash scripts save real time during incident triage, **but clean pipelines only work when inputs, syntax, and line endings are validated up front.**


**Checking arguments, verifying exit codes, and testing failure paths before trusting the output matters just as much in Bash as it does in PowerShell.** ❗
