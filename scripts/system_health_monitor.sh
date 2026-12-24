#!/usr/bin/env bash

# Thresholds
CPU_THRESHOLD=80
MEM_THRESHOLD=80
DISK_THRESHOLD=80
PROC_THRESHOLD=300
LOG_FILE="./system_health.log"

alert() {
    local msg="[$(date '+%Y-%m-%d %H:%M:%S')] ALERT: $1"
    echo "$msg" | tee -a "$LOG_FILE"
}

# Collect metrics
CPU=$(top -bn1 | awk '/Cpu\(s\)/ {print int($2 + $4)}')
MEM=$(free | awk '/Mem:/ {printf "%d", $3/$2 * 100}')
DISK=$(df / | awk 'NR==2 {gsub("%",""); print $5}')
PROCS=$(ps -e --no-headers | wc -l)

echo "CPU: ${CPU}% | Memory: ${MEM}% | Disk: ${DISK}% | Processes: ${PROCS}"

# Check thresholds
[ "$CPU" -gt "$CPU_THRESHOLD" ] && alert "CPU usage is ${CPU}% (threshold: ${CPU_THRESHOLD}%)"
[ "$MEM" -gt "$MEM_THRESHOLD" ] && alert "Memory usage is ${MEM}% (threshold: ${MEM_THRESHOLD}%)"
[ "$DISK" -gt "$DISK_THRESHOLD" ] && alert "Disk usage is ${DISK}% (threshold: ${DISK_THRESHOLD}%)"
[ "$PROCS" -gt "$PROC_THRESHOLD" ] && alert "Running processes: ${PROCS} (threshold: ${PROC_THRESHOLD})"
