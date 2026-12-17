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

apt-get install -y postgresql postgresql-contrib curl unzip jq ca-certificates

curl -fsSL https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip -o /tmp/awscliv2.zip
unzip -q /tmp/awscliv2.zip -d /tmp
/tmp/aws/install
if ! snap list amazon-ssm-agent >/dev/null 2>&1; then
  snap install amazon-ssm-agent --classic
fi

snap start --enable amazon-ssm-agent

CREDENTIALS=""

for attempt in $(seq 1 60); do
  if CREDENTIALS=$(aws secretsmanager get-secret-value \
    --region "${aws_region}" \
    --secret-id "${postgres_secret_name}" \
    --query SecretString \
    --output text 2>/dev/null); then
    if echo "$CREDENTIALS" | jq -e '.replication_password | strings | select(length > 0)' > /dev/null 2>&1; then
      break
    fi
  fi

  sleep 15
done

REPLICATION_PASSWORD=$(echo "$CREDENTIALS" | jq -er '.replication_password')
REPLICATION_USERNAME=$(echo "$CREDENTIALS" | jq -er '.replication_username')

PG_VERSION=$(pg_lsclusters --no-header | awk 'NR==1 {print $1}')
PG_DATA="/var/lib/postgresql/$PG_VERSION/main"

systemctl stop postgresql

if [ -f "$PG_DATA/standby.signal" ]; then
  systemctl start postgresql
  exit 0
fi

install -m 600 -o postgres -g postgres /dev/null /var/lib/postgresql/.pgpass

printf '%s:5432:*:%s:%s\n' \
  "${primary_ip}" \
  "$REPLICATION_USERNAME" \
  "$REPLICATION_PASSWORD" > /var/lib/postgresql/.pgpass

for attempt in $(seq 1 60); do
  if pg_isready -h "${primary_ip}" -p 5432; then
    break
  fi
  sleep 10
done

pg_isready -h "${primary_ip}" -p 5432

find "$PG_DATA" -mindepth 1 -delete

sudo -u postgres pg_basebackup \
  -h "${primary_ip}" \
  -p 5432 \
  -U "$REPLICATION_USERNAME" \
  -D "$PG_DATA" \
  -Fp -Xs -P -R -w

systemctl enable postgresql
systemctl start postgresql

unset CREDENTIALS REPLICATION_PASSWORD REPLICATION_USERNAME

sudo -u postgres psql -tAc "SELECT pg_is_in_recovery();"
install -d -m 700 /opt/language-exchange

cat > /opt/language-exchange/setup-logging.sh <<'LOGGING_SCRIPT'
${logging_script}
LOGGING_SCRIPT

chmod 700 /opt/language-exchange/setup-logging.sh

bash /opt/language-exchange/setup-logging.sh \
  "${aws_region}" "${resource_prefix}" "postgres-replica"

cat > /opt/language-exchange/postgres-snapshot.sh <<'SNAPSHOT_SCRIPT'
${snapshot_script}
SNAPSHOT_SCRIPT

cat > /opt/language-exchange/setup-snapshot-timer.sh <<'SNAPSHOT_TIMER_SCRIPT'
${snapshot_timer_script}
SNAPSHOT_TIMER_SCRIPT

chmod 700 /opt/language-exchange/postgres-snapshot.sh
chmod 700 /opt/language-exchange/setup-snapshot-timer.sh

bash /opt/language-exchange/setup-snapshot-timer.sh \
  "${aws_region}" "${resource_prefix}" "postgres-replica"