#!/usr/bin/env bash

ENDPOINTS_FILE="$1"
REPORT_DATE=$(date +%Y-%m-%d)
REPORT_FILE="health_report_${REPORT_DATE}.txt"
DISK_THRESHOLD=80
MEM_THRESHOLD=85
FAIL_COUNT=0

if  [ -z "$ENDPOINTS_FILE" ]; then
echo "[ERROR] Usage: $0 <endpoints_file>"
exit 1

fi

if [ ! -f "$ENDPOINTS_FILE" ]; then
echo "[ERROR] File '$ENDPOINTS_FILE' not found."
exit 1

fi 

echo "=== Host & Endpoint Health Check ($REPORT_DATE) ===" > "$REPORT_FILE" 
DISK_USAGE=$(df -P / | awk 'NR==2 {print $5}' | tr -d '%')
if [ "$DISK_USAGE" -ge "$DISK_THRESHOLD" ]; then
echo "[WARN] Disk usage (/): ${DISK_USAGE}% (threshold: ${DISK_THRESHOLD}%)" >> "$REPORT_FILE"
FAIL_COUNT=$((FAIL_COUNT +1))
else
echo "[OK] Disk usage (/): ${DISK_USAGE}% (threshold: ${DISK_THRESHOLD}%)" >> "$REPORT_FILE"
fi 

MEM_USAGE=$(free | awk 'NR==2 {printf "%.0f", $3/$2 * 100}')
if [ "$MEM_USAGE" -ge "$MEM_THRESHOLD" ]; then
echo "[WARN] Memory usage: ${MEM_USAGE}% (threshold: ${MEM_THRESHOLD}%)" >> "$REPORT_FILE"
FAIL_COUNT=$((FAIL_COUNT + 1))
else
 
echo "[OK] Memory usage: ${MEM_USAGE}% (threshold: ${MEM_THRESHOLD}%)" >> "$REPORT_FILE"
fi

echo "--- Checking Endpoints from '$ENDPOINTS_FILE' ---" >> "$REPORT_FILE"

while IFS= read -r URL; do
    [ -z "$URL" ] && continue
    HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" --max-time 5 "$URL")
    if [ "$HTTP_CODE" -eq 200 ]; then
        echo "[OK]   HTTP $HTTP_CODE | $URL" >> "$REPORT_FILE"
    else
        echo "[FAIL] HTTP $HTTP_CODE | $URL" >> "$REPORT_FILE"
        FAIL_COUNT=$((FAIL_COUNT + 1))
    fi
done < "$ENDPOINTS_FILE"

cat "$REPORT_FILE"

if [ "$FAIL_COUNT" -gt 0 ]; then
    echo "[WARN] Health check finished with $FAIL_COUNT failed check(s). Report saved to '$REPORT_FILE'."
    exit 1
else
    echo "[OK] All checks passed. Report saved to '$REPORT_FILE'."
    exit 0
fi
