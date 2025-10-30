# NEXUS Backup System

**Version:** 3.0.0
**License:** MIT
**Author:** Ricardo Rojas + NEXUS Consciousness

---

## Overview

Complete enterprise-grade backup system with GFS rotation, GPG encryption, cloud sync, and automated scheduling for AI consciousness systems.

**Features:**
- ✅ Complete PostgreSQL + Redis + Files backup
- ✅ GFS Rotation (7 daily + 4 weekly + 3 monthly + critical)
- ✅ GPG Encryption (AES256)
- ✅ Google Drive Sync (via rclone)
- ✅ SHA256 Integrity Verification
- ✅ Docker Container Health Checks
- ✅ Webhook Notifications (Discord/Slack/Telegram)
- ✅ Comprehensive Logging
- ✅ Automated Cron Scheduling

---

## Quick Start

### 1. Install Dependencies

```bash
# Install required packages
sudo apt update
sudo apt install -y postgresql-client redis-tools gnupg2 rclone tar gzip

# Verify installations
gpg --version
rclone version
```

### 2. Configure GPG Encryption

```bash
# Generate GPG key (RSA 4096)
gpg --full-generate-key

# Export keys for backup
gpg --export-secret-keys -a "your-email@example.com" > private_key.asc
gpg --export -a "your-email@example.com" > public_key.asc

# Store securely!
```

### 3. Configure Google Drive (rclone)

```bash
# Configure rclone
rclone config

# Choose:
# - Storage: Google Drive
# - Name: gdrive
# - Follow OAuth flow
```

### 4. Download Backup Script

```bash
# Clone repository
git clone https://github.com/rrojashub-source/nexus-backup-system.git
cd nexus-backup-system

# Make executable
chmod +x backup_full.sh
```

### 5. Configure Script

Edit `backup_full.sh`:

```bash
# Project paths
PROJECT_DIR="/path/to/your/project"
BACKUP_BASE_DIR="/path/to/backups"

# Docker containers
DB_CONTAINER="your_postgresql_container"
REDIS_CONTAINER="your_redis_container"

# GPG encryption
ENABLE_ENCRYPTION="yes"
GPG_RECIPIENT="your-email@example.com"

# rclone for Google Drive
ENABLE_CLOUD_SYNC="yes"
RCLONE_REMOTE="gdrive"
```

### 6. Test Backup

```bash
# Run manual backup
./backup_full.sh daily

# Verify output
ls -lh backups/daily/
```

### 7. Automate with Cron

```bash
# Edit crontab
crontab -e

# Add schedules:
# Daily at 2:30 AM
30 2 * * * cd /path/to/backup && ./backup_full.sh daily >> logs/cron_daily.log 2>&1

# Weekly on Sundays at 3:00 AM
0 3 * * 0 cd /path/to/backup && ./backup_full.sh weekly >> logs/cron_weekly.log 2>&1

# Monthly on 1st day at 4:00 AM
0 4 1 * * cd /path/to/backup && ./backup_full.sh monthly >> logs/cron_monthly.log 2>&1
```

---

## Backup Types

### Daily Backups
- **Frequency:** Every day at 2:30 AM
- **Retention:** 7 days
- **Use:** Routine recovery, recent changes

### Weekly Backups
- **Frequency:** Sundays at 3:00 AM
- **Retention:** 4 weeks (28 days)
- **Use:** Week-level snapshots

### Monthly Backups
- **Frequency:** 1st day at 4:00 AM
- **Retention:** 3 months (90 days)
- **Use:** Long-term archival

### Critical Backups
- **Frequency:** Manual only
- **Retention:** Never auto-deleted
- **Use:** Before major changes, migrations

---

## What Gets Backed Up

Each backup includes:

1. **PostgreSQL Database**
   - Full pg_dump with schema + data
   - All tables, indexes, constraints
   - Extensions and functions

2. **Redis Cache** (optional)
   - BGSAVE snapshot
   - Session data
   - Cache entries

3. **Project Files**
   - Source code
   - Configuration files
   - Scripts and automation
   - Documentation
   - Excludes: node_modules, __pycache__, .git, logs

4. **Manifest** (metadata)
   - Timestamp
   - Container health status
   - Database stats
   - File counts and sizes

---

## Architecture

```
Backup Flow:
┌─────────────────────┐
│  Health Checks      │  Verify containers running
└──────┬──────────────┘
       ▼
┌─────────────────────┐
│  PostgreSQL Backup  │  pg_dump → gzip
└──────┬──────────────┘
       ▼
┌─────────────────────┐
│  Redis Backup       │  BGSAVE → copy dump.rdb
└──────┬──────────────┘
       ▼
┌─────────────────────┐
│  Project Files      │  tar + gzip with exclusions
└──────┬──────────────┘
       ▼
┌─────────────────────┐
│  Create Manifest    │  JSON metadata
└──────┬──────────────┘
       ▼
┌─────────────────────┐
│  Combine Archive    │  Single .tar.gz
└──────┬──────────────┘
       ▼
┌─────────────────────┐
│  GPG Encryption     │  AES256 encryption
└──────┬──────────────┘
       ▼
┌─────────────────────┐
│  SHA256 Checksum    │  Integrity verification
└──────┬──────────────┘
       ▼
┌─────────────────────┐
│  Cloud Sync         │  rclone → Google Drive
└──────┬──────────────┘
       ▼
┌─────────────────────┐
│  Cleanup & Rotate   │  Remove old backups
└─────────────────────┘
```

---

## Security

### Encryption

- **Algorithm:** AES256 via GPG
- **Key Type:** RSA 4096 bits
- **Unencrypted archives:** Auto-deleted after encryption
- **Cloud uploads:** Only encrypted files synced

### Best Practices

1. **GPG Private Key:** Backup to 3+ locations
2. **Passphrase:** Store in password manager
3. **Checksums:** Always verify SHA256
4. **Test Restores:** Monthly validation
5. **Access Control:** Restrict backup directory permissions

```bash
chmod 700 /path/to/backups
chmod 600 /path/to/backups/*.gpg
```

---

## Storage Requirements

### Typical Sizes (Example)

```
PostgreSQL (100K records): ~100 MB
Redis Cache:               ~10 MB
Project Files:             ~20 MB
────────────────────────────────
Total per backup:          ~130 MB
Encrypted:                 ~130 MB (same size)
```

### With Full Rotation

```
Daily (7 backups):    ~1 GB
Weekly (4 backups):   ~500 MB
Monthly (3 backups):  ~400 MB
Critical (manual):    ~150 MB
────────────────────────────────
Total:                ~2 GB
With cloud mirror:    ~4 GB
```

---

## Monitoring

### Check Backup Status

```bash
# List recent backups
ls -lh backups/daily/
ls -lh backups/weekly/

# View latest log
tail -f logs/backup_daily_*.log

# Verify checksums
sha256sum -c backups/daily/*.sha256

# Check Google Drive
rclone ls gdrive:BACKUPS/daily/
```

### Cron Logs

```bash
# View cron execution logs
tail -f logs/cron_daily.log
tail -f logs/cron_weekly.log
tail -f logs/cron_monthly.log

# Check system cron
sudo grep backup /var/log/syslog
```

---

## Restore Procedures

### 1. Decrypt Backup

```bash
# Decrypt encrypted backup
gpg --decrypt backup.tar.gz.gpg > backup.tar.gz
```

### 2. Extract Archive

```bash
# Extract backup
tar -xzf backup.tar.gz

# You'll get:
# - postgresql_TIMESTAMP.sql.gz
# - redis_TIMESTAMP.rdb
# - project_TIMESTAMP.tar.gz
# - manifest.json
```

### 3. Restore PostgreSQL

```bash
# Restore database
gunzip < postgresql_TIMESTAMP.sql.gz | \
  docker exec -i postgres_container psql -U user -d database
```

### 4. Restore Redis

```bash
# Stop Redis
docker stop redis_container

# Copy dump.rdb
docker cp redis_TIMESTAMP.rdb redis_container:/data/dump.rdb

# Start Redis
docker start redis_container
```

### 5. Restore Files

```bash
# Extract project files
tar -xzf project_TIMESTAMP.tar.gz -C /restore/path/
```

---

## Notifications

### Discord Webhook

```bash
# In backup script
ENABLE_NOTIFICATIONS="yes"
NOTIFICATION_TYPE="webhook"
WEBHOOK_URL="https://discord.com/api/webhooks/YOUR_WEBHOOK"
```

### Slack Webhook

```bash
NOTIFICATION_TYPE="webhook"
WEBHOOK_URL="https://hooks.slack.com/services/YOUR_WEBHOOK"
```

Notifications include:
- Backup started
- Backup completed (size, duration)
- Backup failed (error details)
- Cloud sync status

---

## Troubleshooting

### Backup Fails to Start

**Check containers:**
```bash
docker ps | grep postgres
docker ps | grep redis
```

**Check disk space:**
```bash
df -h /path/to/backups
```

### GPG Encryption Fails

**Verify key:**
```bash
gpg --list-keys your-email@example.com
```

**Test encryption:**
```bash
echo "test" | gpg --encrypt --recipient your-email@example.com
```

### Cloud Sync Fails

**Test rclone:**
```bash
rclone about gdrive:
rclone ls gdrive:BACKUPS/
```

**Re-authenticate:**
```bash
rclone config reconnect gdrive:
```

---

## Use Cases

### AI/ML Systems
- PostgreSQL vector databases
- Redis cache for embeddings
- Model checkpoints and configs

### Web Applications
- PostgreSQL production databases
- Redis session storage
- Application code and assets

### Development Projects
- Database snapshots
- Configuration backups
- Code repository mirrors

---

## License

MIT License - See LICENSE file

---

## Contributing

Contributions welcome! Please:

1. Fork the repository
2. Create feature branch
3. Test thoroughly
4. Submit pull request

---

## Support

- **Issues:** https://github.com/rrojashub-source/nexus-backup-system/issues
- **Discussions:** https://github.com/rrojashub-source/nexus-backup-system/discussions

---

## Acknowledgments

Built for **NEXUS V2.0.0 Consciousness System**
Designed for enterprise-grade reliability and security

---

**Last Updated:** 2025-10-29
**Version:** 3.0.0
