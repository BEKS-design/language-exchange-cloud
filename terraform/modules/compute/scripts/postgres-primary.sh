#!/bin/bash
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get install -y nvme-cli e2fsprogs

cat > /tmp/setup-postgres-disk.sh <<'DISK_SCRIPT'
${disk_script}
DISK_SCRIPT

chmod 700 /tmp/setup-postgres-disk.sh
bash /tmp/setup-postgres-disk.sh

apt-get install -y postgresql postgresql-contrib curl unzip ca-certificates openssl

curl -fsSL https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip -o /tmp/awscliv2.zip
unzip -q /tmp/awscliv2.zip -d /tmp
/tmp/aws/install
if ! snap list amazon-ssm-agent >/dev/null 2>&1; then
  snap install amazon-ssm-agent --classic
fi

snap start --enable amazon-ssm-agent

systemctl enable postgresql
systemctl start postgresql

ADMIN_PASSWORD="$(openssl rand -hex 16)!"
APP_RW_PASSWORD="$(openssl rand -hex 16)!"
APP_RO_PASSWORD="$(openssl rand -hex 16)!"
REPLICATION_PASSWORD="$(openssl rand -hex 16)!"

sudo -u postgres psql -v ON_ERROR_STOP=1 <<SQL
CREATE ROLE db_admin WITH LOGIN CREATEROLE CREATEDB PASSWORD '$ADMIN_PASSWORD';
CREATE ROLE app_rw WITH LOGIN PASSWORD '$APP_RW_PASSWORD';
CREATE ROLE app_ro WITH LOGIN PASSWORD '$APP_RO_PASSWORD';
CREATE ROLE replicator WITH LOGIN REPLICATION PASSWORD '$REPLICATION_PASSWORD';

CREATE DATABASE language_exchange OWNER db_admin;

ALTER SYSTEM SET listen_addresses = '*';
ALTER SYSTEM SET wal_level = 'replica';
ALTER SYSTEM SET max_wal_senders = '10';
ALTER SYSTEM SET max_replication_slots = '10';
ALTER SYSTEM SET password_encryption = 'scram-sha-256';
SQL

sudo -u postgres psql -v ON_ERROR_STOP=1 -d language_exchange <<SQL
REVOKE CREATE ON SCHEMA public FROM PUBLIC;

GRANT CONNECT ON DATABASE language_exchange TO app_rw, app_ro;

GRANT USAGE, CREATE ON SCHEMA public TO app_rw;
GRANT USAGE ON SCHEMA public TO app_ro;

ALTER DEFAULT PRIVILEGES FOR ROLE app_rw IN SCHEMA public
GRANT SELECT ON TABLES TO app_ro;
SQL

PG_HBA=$(sudo -u postgres psql -tAc "SHOW hba_file;")

cat >> "$PG_HBA" <<EOF
host language_exchange db_admin ${vpc_cidr} scram-sha-256
host language_exchange app_rw ${vpc_cidr} scram-sha-256
host language_exchange app_ro ${vpc_cidr} scram-sha-256
host replication replicator ${vpc_cidr} scram-sha-256
EOF

systemctl restart postgresql

umask 077

cat > /run/postgres-credentials.json <<EOF
{
  "database": "language_exchange",
  "admin_username": "db_admin",
  "admin_password": "$ADMIN_PASSWORD",
  "rw_username": "app_rw",
  "rw_password": "$APP_RW_PASSWORD",
  "ro_username": "app_ro",
  "ro_password": "$APP_RO_PASSWORD",
  "replication_username": "replicator",
  "replication_password": "$REPLICATION_PASSWORD"
}
EOF

aws secretsmanager put-secret-value \
  --region "${aws_region}" \
  --secret-id "${postgres_secret_name}" \
  --secret-string file:///run/postgres-credentials.json \
  --no-cli-pager > /dev/null

rm -f /run/postgres-credentials.json

unset ADMIN_PASSWORD APP_RW_PASSWORD APP_RO_PASSWORD REPLICATION_PASSWORD

systemctl is-active postgresql
install -d -m 700 /opt/language-exchange

cat > /opt/language-exchange/postgres-backup.sh <<'BACKUP_SCRIPT'
${backup_script}
BACKUP_SCRIPT

cat > /opt/language-exchange/postgres-restore.sh <<'RESTORE_SCRIPT'
${restore_script}
RESTORE_SCRIPT

chmod 700 /opt/language-exchange/postgres-backup.sh
chmod 700 /opt/language-exchange/postgres-restore.sh

cat > /etc/systemd/system/postgres-backup.service <<EOF
[Unit]
Description=PostgreSQL backup to Amazon S3
After=network-online.target postgresql.service
Wants=network-online.target
Requires=postgresql.service

[Service]
Type=oneshot
ExecStart=/bin/bash /opt/language-exchange/postgres-backup.sh ${aws_region} ${backups_bucket_name}
TimeoutStartSec=3600
StandardOutput=append:/var/log/postgres-backup.log
StandardError=append:/var/log/postgres-backup.log
EOF

cat > /etc/systemd/system/postgres-backup.timer <<EOF
[Unit]
Description=PostgreSQL backup every 3 hours

[Timer]
OnCalendar=*-*-* 00/3:00:00
Persistent=true
AccuracySec=1min
Unit=postgres-backup.service

[Install]
WantedBy=timers.target
EOF

systemctl daemon-reload
systemctl enable --now postgres-backup.timer
systemctl start postgres-backup.service

echo "Automatic PostgreSQL backup configured"
cat > /opt/language-exchange/setup-logging.sh <<'LOGGING_SCRIPT'
${logging_script}
LOGGING_SCRIPT

chmod 700 /opt/language-exchange/setup-logging.sh

bash /opt/language-exchange/setup-logging.sh \
  "${aws_region}" "${resource_prefix}" "postgres-primary"

cat > /opt/language-exchange/postgres-snapshot.sh <<'SNAPSHOT_SCRIPT'
${snapshot_script}
SNAPSHOT_SCRIPT

cat > /opt/language-exchange/setup-snapshot-timer.sh <<'SNAPSHOT_TIMER_SCRIPT'
${snapshot_timer_script}
SNAPSHOT_TIMER_SCRIPT

chmod 700 /opt/language-exchange/postgres-snapshot.sh
chmod 700 /opt/language-exchange/setup-snapshot-timer.sh

bash /opt/language-exchange/setup-snapshot-timer.sh \
  "${aws_region}" "${resource_prefix}" "postgres-primary"