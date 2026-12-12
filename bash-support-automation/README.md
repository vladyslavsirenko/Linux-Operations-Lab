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
