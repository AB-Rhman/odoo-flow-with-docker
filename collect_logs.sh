#!/bin/sh
# Log collector script that saves logs from all containers daily

LOG_DIR="/logs"
DATE=$(date +%Y-%m-%d)
TODAY_DIR="${LOG_DIR}/${DATE}"
CONTAINERS="db odoo nginx"

# Create today's log directory
mkdir -p "$TODAY_DIR"

# Function to collect logs from a container
collect_container_logs() {
    local service=$1
    local log_file="${TODAY_DIR}/${service}.log"

    # Get container name - try multiple patterns
    local full_container_name=$(docker ps --filter "name=${service}" --format "{{.Names}}" | head -1)

    if [ -z "$full_container_name" ]; then
        echo "[$(date +%Y-%m-%d\ %H:%M:%S)] Container ${service} not found, skipping..." >> "${TODAY_DIR}/collector.log"
        return
    fi

    # Collect logs from the start of today with timestamps
    # Use --since with today's date at 00:00:00 to get all logs for today
    local since_time="$(date +%Y-%m-%d)T00:00:00"

    # Fetch logs from the start of today with timestamps
    # Store in temp file first, then merge to avoid duplicates
    local temp_file="${log_file}.tmp"
    docker logs --since "$since_time" --timestamps "$full_container_name" 2>&1 > "$temp_file"

    # Merge with existing logs and remove duplicates, keeping chronological order
    if [ -f "$log_file" ]; then
        cat "$log_file" "$temp_file" | sort -u > "${log_file}.merged" && mv "${log_file}.merged" "$log_file"
        rm -f "$temp_file"
    else
        mv "$temp_file" "$log_file"
    fi

    echo "[$(date +%Y-%m-%d\ %H:%M:%S)] Collected logs from ${service} (container: ${full_container_name})" >> "${TODAY_DIR}/collector.log"
}

# Initialize collector log
echo "[$(date +%Y-%m-%d\ %H:%M:%S)] Log collector started" >> "${TODAY_DIR}/collector.log"

# Main loop - collect logs every 5 minutes
while true; do
    # Check if we're in a new day
    CURRENT_DATE=$(date +%Y-%m-%d)
    if [ "$CURRENT_DATE" != "$DATE" ]; then
        DATE=$CURRENT_DATE
        TODAY_DIR="${LOG_DIR}/${DATE}"
        mkdir -p "$TODAY_DIR"
        echo "[$(date +%Y-%m-%d\ %H:%M:%S)] New day detected, created directory: ${TODAY_DIR}" >> "${TODAY_DIR}/collector.log"
    fi

    # Collect logs from all containers
    for container in $CONTAINERS; do
        collect_container_logs "$container"
    done

    # Create a summary file with all logs combined
    cat "${TODAY_DIR}/db.log" "${TODAY_DIR}/odoo.log" "${TODAY_DIR}/nginx.log" 2>/dev/null | sort > "${TODAY_DIR}/all.log" 2>/dev/null || true

    # Wait 5 minutes before next collection
    sleep 300
done