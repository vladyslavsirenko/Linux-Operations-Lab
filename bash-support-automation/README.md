# Bash Support Automation ⚙️🐧

## 1. Scenario
- **Lab Environment:** Ubuntu Linux VM (VirtualBox), GNU Bash.

> Instead of manually scrolling through raw application logs during an incident, **I automated L1/L2 log triage and error frequency reporting with Bash.**

**Goal for this lab:**
- Validate script inputs before processing so missing arguments or bad paths fail cleanly with a non-zero exit code.
- Count total `ERROR` and `WARN` events in an application log.
- Rank recurring `service + error code` pairs by frequency to isolate the primary failure quickly.
- Export a dated plain-text report ready to attach to an incident ticket or L2/L3 escalation.

*Date of Lab: 12 December 2026*

---

### 📂 Lab Setup & Input Data

**Linux Environment:**
- **Host:** Ubuntu Linux VM (`VirtualBox` + Guest Additions shared folder for host transfer)
- **Scripts Folder:** `~/Linux-Operations-Lab/bash-support-automation/scripts-and-data`
- **Permissions:** Executable bit set via `chmod +x 1-log-triage.sh`

**Sample Application Log Format (`sample_app.log`, 12 entries):**
| Column | Field | Example Value |
| :--- | :--- | :--- |
| `$1` | Date | `2026-12-12` |
| `$2` | Timestamp | `08:02:45` |
| `$3` | Severity Level | **ERROR** / **WARN** / **INFO** |
| `$4` | Service Name | `payment-api`, `db-connector`, `auth-service`, `api-gateway` |
| `$5` | Error / Status Code | `HTTP_502`, `DB_TIMEOUT`, `HTTP_504`, `OAUTH_INVALID_TOKEN` |

*Each log entry is space-delimited, so the script extracts columns `$4` (service) and `$5` (error code) directly with `awk`.*

---

### 🎯 Scripts & Test Results

| Script | Support Task | Input | What it does |
| :--- | :--- | :--- | :--- |
| `1-log-triage.sh` | **Incident Log Triage** | `<path_to_log_file>` | Validates input file, counts `ERROR`/`WARN` lines, ranks top recurring errors, exports `triage_report_YYYY-MM-DD.txt` |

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

### ⚠️ What Could Go Wrong

- **Windows line endings (`CRLF`) and missing trailing newline:**

> During setup I created `sample_app.log` in Windows Notepad and copied it into Ubuntu through a shared folder. The file arrived with `CRLF` line endings and no trailing newline, so `wc -l` reported `11` lines instead of `12`.

Stripping `\r` with `sed -i 's/\r$//'` and appending a final newline fixed the file, though logs pulled from mixed Windows/Linux hosts can still break text pipelines if line endings are not normalized first.

- **Rigid column positions in `awk`:**

> The aggregation pipeline pulls `$4` and `$5` assuming every line keeps the same single-space column layout.

If a service adds an extra field (like a request ID before the service name) or switches to JSON logging, `$4` and `$5` will grab the wrong tokens and corrupt the ranking.

- **Broad keyword matching with `grep`:**

> `grep -c "ERROR"` counts any line containing the word `ERROR` anywhere in the text, not strictly in the severity column (`$3`).

An `INFO` line with text like `Recovered from previous ERROR` would inflate the error count. Filtering specifically on `$3 == "ERROR"` with `awk` would prevent false positives.

- **Same-day report overwrite:**

> The report filename uses only the date (`triage_report_YYYY-MM-DD.txt`) and starts with `>`, which overwrites any existing file with the same name.

Running triage twice during the same shift replaces the earlier snapshot. Including hours and minutes (`%Y-%m-%d_%H-%M-%S`) would preserve every report for the incident timeline.

---

## 💡 What I learned:

Switching from PowerShell on Windows Server to Bash on Ubuntu showed **how unforgiving shell syntax is and how cleanly small Unix tools snap together once the formatting is right.**

### Shebang, file permissions, and Bash `if` syntax.

Linux does not run a `.sh` file just because of its extension — it needs the executable bit (`chmod +x`) and an exact shebang (`#!/usr/bin/env bash`) on line 1. A single typo in the path (`/user/` instead of `/usr/`) or writing `#1` instead of `#!` stops the interpreter from loading.

I also learned that Bash `if` conditions require square brackets with mandatory spaces (`if [ -z "$LOG_FILE" ]; then`) rather than parentheses, and that missing `$` before a variable name (`'LOG_FILE'` instead of `'$LOG_FILE'`) prints the literal text instead of its value ([GNU Bash Reference Manual](https://www.gnu.org/software/bash/manual/bash.html)).  

### Validate inputs and verify exit codes (`$?`).

Checking for missing arguments (`-z`) and missing files (`! -f`) at the top of the script keeps failures predictable. Testing `echo $?` right after each run confirmed `1` on errors and `0` on success — and also showed me that `$?` always reflects the *immediately preceding* command (a mistyped command returns `127` for "command not found").

### Text pipelines (`|`) vs PowerShell object pipelines.

In PowerShell, pipelines pass structured objects between cmdlets. In Linux, each tool processes plain text streams and does one job well:
- [grep](https://man7.org/linux/man-pages/man1/grep.1.html) filters down to `ERROR` lines.
- [awk](https://www.gnu.org/software/gawk/manual/gawk.html) extracts only columns `$4` and `$5` (catching an extra stray `}` outside the single quotes taught me how strictly `awk` parses its program block vs filenames).
- [sort](https://man7.org/linux/man-pages/man1/sort.1.html) groups identical lines next to each other because [uniq](https://man7.org/linux/man-pages/man1/uniq.1.html) (`uniq -c`) only counts adjacent duplicates.
- `sort -nr` sorts numerically in reverse so the loudest error sits at the top.

### Redirection (`>` vs `>>`) and cross-OS file hygiene.

Using `>` initializes a clean report file while `>>` appends subsequent lines and pipeline output without wiping the header. Testing a file created on Windows also reinforced checking `file <filename>` and converting `CRLF` to `LF` before running Linux utilities against external files.

### Main takeaway.
Even a 25-line Bash script saves real time during incident triage, **but clean pipelines only work when inputs, syntax, and line endings are validated up front.**


**Checking arguments, verifying exit codes, and testing failure paths before trusting the output matters just as much in Bash as it does in PowerShell.** ❗
