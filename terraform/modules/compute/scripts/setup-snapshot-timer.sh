#!/bin/bash
set -euo pipefail

AWS_REGION="$1"
RESOURCE_PREFIX="$2"
ROLE="$3"

cat > /etc/systemd/system/postgres-snapshot.service <<EOF
[Unit]
Description=PostgreSQL EBS Snapshot
After=network-online.target postgresql.service
Wants=network-online.target
RequiresMountsFor=/var/lib/postgresql

[Service]
Type=oneshot
ExecStart=/bin/bash /opt/language-exchange/postgres-snapshot.sh $AWS_REGION $RESOURCE_PREFIX $ROLE
TimeoutStartSec=3600
EOF

cat > /etc/systemd/system/postgres-snapshot.timer <<EOF
[Unit]
Description=PostgreSQL EBS Snapshot every 3 hours

[Timer]
OnBootSec=30min
OnUnitActiveSec=3h
Unit=postgres-snapshot.service

[Install]
WantedBy=timers.target
EOF

systemctl daemon-reload
systemctl enable --now postgres-snapshot.timer

echo "Automatic EBS snapshots configured"