#!/usr/bin/env bash

LOG_FILE="$1"
REPORT_DATE=$(date +%Y-%m-%d)
REPORT_FILE="triage_report_${REPORT_DATE}.txt"

if [ -z "$LOG_FILE" ]; then
echo "[ERROR] Usage: $0 <path_to_log_file>"
exit 1
fi 
if [ ! -f "$LOG_FILE" ]; then
  echo "[ERROR] File '$LOG_FILE' not found."
  exit 1
fi

ERROR_COUNT=$(grep -c "ERROR" "$LOG_FILE")
WARN_COUNT=$(grep -c "WARN" "$LOG_FILE")

echo "=== LOG Triage Report ($REPORT_DATE) ===" > "$REPORT_FILE"
echo "Source file: $LOG_FILE" >> "$REPORT_FILE"
echo "Total ERRORS: $ERROR_COUNT | Total WARNS: $WARN_COUNT" >> "$REPORT_FILE"
echo "--- Top Errors (Count | Service | Error Code) ---" >> "$REPORT_FILE"

grep "ERROR" "$LOG_FILE" | awk '{print $4, $5}' | sort | uniq -c | sort -nr >> "$REPORT_FILE"

echo "[OK] Analyzed '$LOG_FILE'. Exported report to '$REPORT_FILE'."
cat "$REPORT_FILE"
exit 0 
