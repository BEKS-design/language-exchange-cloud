#!/bin/bash
set -euo pipefail

AWS_REGION="${1:?AWS region is required}"
ECR_REGISTRY="${2:?ECR registry is required}"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

install -d -m 700 /opt/language-exchange

install -m 700 "$SCRIPT_DIR/refresh-ecr.sh" \
  /opt/language-exchange/refresh-ecr.sh

cat > /etc/systemd/system/ecr-refresh.service <<EOF
[Unit]
Description=Refresh Amazon ECR authentication
After=network-online.target k3s.service
Wants=network-online.target
Requires=k3s.service

[Service]
Type=oneshot
ExecStart=/bin/bash /opt/language-exchange/refresh-ecr.sh $AWS_REGION $ECR_REGISTRY
EOF

cat > /etc/systemd/system/ecr-refresh.timer <<EOF
[Unit]
Description=Refresh ECR authentication every 6 hours

[Timer]
OnBootSec=5min
OnUnitActiveSec=6h
Unit=ecr-refresh.service

[Install]
WantedBy=timers.target
EOF

systemctl daemon-reload
systemctl enable --now ecr-refresh.timer
systemctl start ecr-refresh.service

echo "Automatic ECR authentication refresh configured"