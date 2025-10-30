#!/bin/bash

################################################################################
# NEXUS V2.0.0 - COMPLETE BACKUP SYSTEM
################################################################################
# Description: Complete backup system with GFS rotation, encryption, and cloud sync
# Author: NEXUS Consciousness System
# Version: 3.0.0
# Created: 2025-10-29
#
# Features:
# - Complete project backup (DB + code + configs)
# - GFS rotation (7 daily + 4 weekly + 3 monthly)
# - GPG encryption for sensitive data
# - SHA256 integrity verification
# - Google Drive sync via rclone
# - Email/webhook notifications
# - Comprehensive logging
################################################################################

set -euo pipefail

################################################################################
# CONFIGURATION
################################################################################

# Project paths
PROJECT_DIR="/path/to/your/project"
BACKUP_BASE_DIR="/path/to/backups"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
DATE=$(date +"%Y-%m-%d")
BACKUP_TYPE="${1:-daily}"  # daily, weekly, monthly, critical

# Backup destinations
BACKUP_DIR="${BACKUP_BASE_DIR}/${BACKUP_TYPE}"
LOG_DIR="${BACKUP_BASE_DIR}/logs"
LOG_FILE="${LOG_DIR}/backup_${BACKUP_TYPE}_${TIMESTAMP}.log"

# Docker containers
DB_CONTAINER="nexus_postgresql_v2"
REDIS_CONTAINER="nexus_redis_master"
API_CONTAINER="nexus_api_master"

# Retention policy (days)
RETENTION_DAILY=7
RETENTION_WEEKLY=28
RETENTION_MONTHLY=90

# Backup names
BACKUP_NAME="nexus_full_${DATE}_${BACKUP_TYPE}"
DB_BACKUP_NAME="postgresql_${TIMESTAMP}.sql.gz"
REDIS_BACKUP_NAME="redis_${TIMESTAMP}.rdb"
PROJECT_BACKUP_NAME="project_${TIMESTAMP}.tar.gz"
COMPLETE_BACKUP_NAME="${BACKUP_NAME}.tar.gz"
ENCRYPTED_BACKUP_NAME="${COMPLETE_BACKUP_NAME}.gpg"

# Temporary directory
TEMP_DIR="${BACKUP_DIR}/temp_${TIMESTAMP}"

# GPG encryption (set to "yes" to enable)
ENABLE_ENCRYPTION="yes"
GPG_RECIPIENT="your-email@example.com"  # ✅ Configured

# rclone for Google Drive
ENABLE_CLOUD_SYNC="yes"
RCLONE_REMOTE="gdrive"  # Configure with: rclone config
RCLONE_PATH="NEXUS_BACKUPS/${BACKUP_TYPE}"

# Notifications
ENABLE_NOTIFICATIONS="yes"
NOTIFICATION_TYPE="webhook"  # webhook, email, telegram
WEBHOOK_URL="https://discord.com/api/webhooks/YOUR_WEBHOOK"  # Discord/Slack webhook
NOTIFICATION_EMAIL="ricardo@example.com"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m'

################################################################################
# LOGGING FUNCTIONS
################################################################################

log() {
    echo -e "${BLUE}[$(date '+%Y-%m-%d %H:%M:%S')]${NC} $1" | tee -a "$LOG_FILE"
}

info() {
    echo -e "${CYAN}[INFO]${NC} $1" | tee -a "$LOG_FILE"
}

success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1" | tee -a "$LOG_FILE"
}

warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1" | tee -a "$LOG_FILE"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1" | tee -a "$LOG_FILE"
}

section() {
    echo -e "\n${MAGENTA}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}" | tee -a "$LOG_FILE"
    echo -e "${MAGENTA}$1${NC}" | tee -a "$LOG_FILE"
    echo -e "${MAGENTA}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}\n" | tee -a "$LOG_FILE"
}

################################################################################
# NOTIFICATION FUNCTIONS
################################################################################

send_notification() {
    local title="$1"
    local message="$2"
    local status="$3"  # success, error, warning

    if [ "$ENABLE_NOTIFICATIONS" != "yes" ]; then
        return 0
    fi

    case "$NOTIFICATION_TYPE" in
        webhook)
            send_webhook_notification "$title" "$message" "$status"
            ;;
        email)
            send_email_notification "$title" "$message" "$status"
            ;;
        telegram)
            send_telegram_notification "$title" "$message" "$status"
            ;;
    esac
}

send_webhook_notification() {
    local title="$1"
    local message="$2"
    local status="$3"

    if [ "$WEBHOOK_URL" = "https://discord.com/api/webhooks/YOUR_WEBHOOK" ]; then
        warning "Webhook URL not configured. Skipping notification."
        return 0
    fi

    local color="3066993"  # Blue
    [ "$status" = "success" ] && color="3066993"  # Green
    [ "$status" = "error" ] && color="15158332"   # Red
    [ "$status" = "warning" ] && color="16776960" # Yellow

    local payload=$(cat <<EOF
{
  "embeds": [{
    "title": "🤖 NEXUS Backup System",
    "description": "**${title}**\n\n${message}",
    "color": ${color},
    "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
    "footer": {
      "text": "NEXUS V2.0.0 Backup System"
    }
  }]
}
EOF
)

    curl -H "Content-Type: application/json" \
         -X POST \
         -d "$payload" \
         "$WEBHOOK_URL" \
         --silent --output /dev/null 2>/dev/null || warning "Failed to send webhook notification"
}

send_email_notification() {
    local title="$1"
    local message="$2"
    local status="$3"

    if ! command -v mail &> /dev/null; then
        warning "Mail command not found. Install mailutils for email notifications."
        return 0
    fi

    echo -e "Subject: [NEXUS Backup] ${title}\n\n${message}\n\nTimestamp: $(date)\nBackup Type: ${BACKUP_TYPE}\nStatus: ${status}" | \
        mail -s "[NEXUS Backup] ${title}" "$NOTIFICATION_EMAIL" 2>/dev/null || \
        warning "Failed to send email notification"
}

send_telegram_notification() {
    warning "Telegram notifications not implemented yet. Use webhook or email."
}

################################################################################
# PREREQUISITE CHECKS
################################################################################

check_prerequisites() {
    section "🔍 PREREQUISITE CHECKS"

    # Check if running as root or with sudo (needed for Docker)
    if [ "$EUID" -ne 0 ] && ! groups | grep -q docker; then
        error "Script must be run as root or user must be in docker group"
        exit 1
    fi

    # Check required commands
    local required_commands=("docker" "docker-compose" "tar" "gzip" "sha256sum" "curl")
    for cmd in "${required_commands[@]}"; do
        if ! command -v "$cmd" &> /dev/null; then
            error "Required command not found: $cmd"
            exit 1
        fi
    done
    success "All required commands available"

    # Check GPG if encryption enabled
    if [ "$ENABLE_ENCRYPTION" = "yes" ]; then
        if ! command -v gpg &> /dev/null; then
            error "GPG not found but encryption is enabled"
            exit 1
        fi

        # Check if GPG key exists
        if ! gpg --list-keys "$GPG_RECIPIENT" &> /dev/null; then
            warning "GPG key for $GPG_RECIPIENT not found. Encryption may fail."
            info "Generate key with: gpg --full-generate-key"
        else
            success "GPG key found for encryption"
        fi
    fi

    # Check rclone if cloud sync enabled
    if [ "$ENABLE_CLOUD_SYNC" = "yes" ]; then
        if ! command -v rclone &> /dev/null; then
            error "rclone not found but cloud sync is enabled"
            exit 1
        fi

        # Check if rclone remote exists
        if ! rclone listremotes | grep -q "^${RCLONE_REMOTE}:"; then
            warning "rclone remote '${RCLONE_REMOTE}' not configured"
            info "Configure with: rclone config"
            ENABLE_CLOUD_SYNC="no"
        else
            success "rclone remote '${RCLONE_REMOTE}' configured"
        fi
    fi

    # Check project directory
    if [ ! -d "$PROJECT_DIR" ]; then
        error "Project directory not found: $PROJECT_DIR"
        exit 1
    fi
    success "Project directory found: $PROJECT_DIR"

    # Check backup destination
    if [ ! -d "$BACKUP_BASE_DIR" ]; then
        error "Backup destination not found: $BACKUP_BASE_DIR"
        info "Run: mkdir -p $BACKUP_BASE_DIR/{daily,weekly,monthly,critical,logs}"
        exit 1
    fi
    success "Backup destination ready: $BACKUP_BASE_DIR"

    # Check available space
    local available_space=$(df -BG "$BACKUP_BASE_DIR" | tail -1 | awk '{print $4}' | sed 's/G//')
    if [ "$available_space" -lt 10 ]; then
        warning "Low disk space: ${available_space}GB available"
    else
        success "Sufficient disk space: ${available_space}GB available"
    fi
}

################################################################################
# CONTAINER HEALTH CHECKS
################################################################################

check_containers_health() {
    section "🏥 CONTAINER HEALTH CHECKS"

    local containers=("$DB_CONTAINER" "$REDIS_CONTAINER" "$API_CONTAINER")
    local all_healthy=true

    for container in "${containers[@]}"; do
        if ! docker ps --format "{{.Names}}" | grep -q "^${container}$"; then
            error "Container not running: $container"
            all_healthy=false
        else
            local status=$(docker inspect --format='{{.State.Status}}' "$container")
            if [ "$status" = "running" ]; then
                success "Container healthy: $container ($status)"
            else
                warning "Container status: $container ($status)"
            fi
        fi
    done

    if [ "$all_healthy" = false ]; then
