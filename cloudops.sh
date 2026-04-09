#srilekha_gade_cloudambassadors_c@srilekha-ssh-practice:~$ cat cloudops.sh
# CloudOps Automation Script
# Author: Srilekha
#!/bin/bash

 
set -euo pipefail

ACTION=${1:-}

usage() {
        echo "Usage: $0 {deploy|backup|monitor|logs|service}"
        exit 1
}


# ---------------- FUNCTIONS ---------------- #

deploy_app() {
    echo " Starting deployment..."

    APP_DIR="/home/srilekha_gade_cloudambassadors_c/GitHub-Actions-Demo" 
    SERVICE_NAME="nginx"     # change if needed

    echo " Pulling latest code..."
    cd "$APP_DIR" || { echo " App directory not found"; exit 1; }

    git pull origin main || {
        echo " Git pull failed!"
        rollback
        exit 1
    }

    echo " Restarting service..."
    sudo systemctl restart "$SERVICE_NAME" || {
        echo " Service restart failed!"
        rollback
        exit 1
    }

    echo " Deployment successful!"
}
rollback() {
    echo " Rolling back..."

    git reset --hard HEAD~1
    sudo  systemctl restart nginx

    echo " Rollback completed"
}

backup_data() {
    echo "📦 Starting backup..."

    SOURCE_DIR="/home/srilekha_gade_cloudambassadors_c/GitHub-Actions-Demo"
    BACKUP_DIR="/home/srilekha_gade_cloudambassadors_c/backups"
    RETENTION_DAYS=7

    # Create backup directory if not exists
    mkdir -p "$BACKUP_DIR"

    # Timestamp
    TIMESTAMP=$(date +"%Y-%m-%d_%H-%M-%S")

    BACKUP_FILE="$BACKUP_DIR/backup_$TIMESTAMP.tar.gz"

    echo "📁 Creating backup..."
    tar -czf "$BACKUP_FILE" "$SOURCE_DIR" || {
        echo "❌ Backup failed!"
        exit 1
    }

    echo "✅ Backup created: $BACKUP_FILE"

    # Delete old backups
    echo " Cleaning old backups..."
    find "$BACKUP_DIR" -type f -name "*.tar.gz" -mtime +$RETENTION_DAYS -exec rm -f {} \;

    echo " Old backups removed (older than $RETENTION_DAYS days)"
}

monitor_system() {
    echo "📊 Monitoring system..."

    LOG_FILE="/home/srilekha_gade_cloudambassadors_c/monitor.log"

    CPU_THRESHOLD=80
    MEM_THRESHOLD=80
    DISK_THRESHOLD=80

    # ---------------- CPU ---------------- #
    CPU_USAGE=$(top -bn1 | grep "Cpu(s)" | awk '{print 100 - $8}')
    CPU_USAGE_INT=${CPU_USAGE%.*}

    echo "CPU Usage: $CPU_USAGE_INT%"

    if [ "$CPU_USAGE_INT" -gt "$CPU_THRESHOLD" ]; then
        echo "⚠️ High CPU Usage: $CPU_USAGE_INT%" | tee -a "$LOG_FILE"
    fi

    # ---------------- MEMORY ---------------- #
    MEM_USAGE=$(free | grep Mem | awk '{print ($3/$2) * 100}')
    MEM_USAGE_INT=${MEM_USAGE%.*}

    echo "Memory Usage: $MEM_USAGE_INT%"

    if [ "$MEM_USAGE_INT" -gt "$MEM_THRESHOLD" ]; then
        echo "⚠️ High Memory Usage: $MEM_USAGE_INT%" | tee -a "$LOG_FILE"
    fi

    # ---------------- DISK ---------------- #
    DISK_USAGE=$(df -h / | awk 'NR==2 {print $5}' | sed 's/%//')

    echo "Disk Usage: $DISK_USAGE%"

    if [ "$DISK_USAGE" -gt "$DISK_THRESHOLD" ]; then
        echo "⚠️ High Disk Usage: $DISK_USAGE%" | tee -a "$LOG_FILE"
    fi

    echo "✅ Monitoring completed"
}

analyze_logs() {
    echo "📄 Analyzing logs..."

    LOG_FILE="/var/log/syslog"   # default (Ubuntu/Debian)
    AUTH_LOG="/var/log/auth.log"
    OUTPUT_FILE="/home/srilekha_gade_cloudambassadors_c/log_analysis.txt"

    echo "📝 Writing results to $OUTPUT_FILE"

    # Clear old report
    > "$OUTPUT_FILE"

    # ---------------- ERRORS ---------------- #
    echo "🔴 System Errors:" >> "$OUTPUT_FILE"
    sudo grep -i "error" "$LOG_FILE" | tail -10 >> "$OUTPUT_FILE"

    # ---------------- FAILED SSH ---------------- #
    echo -e "\n🚫 Failed SSH Logins:" >> "$OUTPUT_FILE"
    sudo grep "Failed password" "$AUTH_LOG" | tail -10 >> "$OUTPUT_FILE"

    # ---------------- IP Extraction ---------------- #
    echo -e "\n🌐 Suspicious IPs:" >> "$OUTPUT_FILE"
    sudo grep "Failed password" "$AUTH_LOG" | awk '{print $11}' | sort | uniq -c | sort -nr >> "$OUTPUT_FILE"

    echo "✅ Log analysis completed. Check: $OUTPUT_FILE"
}

manage_service() {
    ACTION_TYPE=${2:-}
    SERVICE_NAME=${3:-}

    # Validate inputs
    if [ -z "$ACTION_TYPE" ] || [ -z "$SERVICE_NAME" ]; then
        echo "❌ Usage: $0 service {start|stop|status} <service_name>"
        exit 1
    fi

    echo "⚙️ Service Action: $ACTION_TYPE on $SERVICE_NAME"

    case "$ACTION_TYPE" in
        start)
            sudo systemctl start "$SERVICE_NAME" || {
                echo "❌ Failed to start $SERVICE_NAME"
                exit 1
            }
            echo "✅ $SERVICE_NAME started successfully"
            ;;

        stop)
            sudo systemctl stop "$SERVICE_NAME" || {
                echo "❌ Failed to stop $SERVICE_NAME"
                exit 1
            }
            echo "✅ $SERVICE_NAME stopped successfully"
            ;;

        status)
            sudo systemctl status "$SERVICE_NAME"
            ;;

        *)
            echo "❌ Invalid action! Use start | stop | status"
            exit 1
            ;;
    esac
}

case "$ACTION" in
    deploy)
        deploy_app
        ;;
    backup)
        backup_data
        ;;
    monitor)
        monitor_system
        ;;
    logs)
        analyze_logs
        ;;
    service)
        manage_service "$@"
        ;;
    *)
        usage
        ;;
esac
