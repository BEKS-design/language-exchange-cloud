#!/bin/bash
set -euo pipefail

AWS_REGION="${1:?AWS region is required}"
RESOURCE_PREFIX="${2:?Resource prefix is required}"
ROLE="${3:?Instance role is required}"

curl -fsSL \
  https://amazoncloudwatch-agent.s3.amazonaws.com/ubuntu/amd64/latest/amazon-cloudwatch-agent.deb \
  -o /tmp/amazon-cloudwatch-agent.deb

dpkg -i /tmp/amazon-cloudwatch-agent.deb

CONFIG_DIR="/opt/aws/amazon-cloudwatch-agent/etc"

mkdir -p "$CONFIG_DIR"

python3 - "$AWS_REGION" "$RESOURCE_PREFIX" "$ROLE" <<'PY'
import json
import sys

region, prefix, role = sys.argv[1:]

def log_entry(path, group, stream):
    return {
        "file_path": path,
        "log_group_name": f"/{prefix}/{group}",
        "log_stream_name": "{instance_id}/" + stream
    }

logs = []

if role in ("k3s-server", "k3s-agent"):
    logs.append(
        log_entry("/var/log/k3s.log", "k3s", role)
    )

if role == "k3s-agent":
    logs.append(
        log_entry(
            "/var/log/containers/*_language-exchange_*.log",
            "application",
            "containers"
        )
    )

if role in ("postgres-primary", "postgres-replica"):
    logs.append(
        log_entry(
            "/var/log/postgresql/postgresql-*-main.log",
            "postgresql",
            role
        )
    )

if role == "postgres-primary":
    logs.append(
        log_entry(
            "/var/log/postgres-backup.log",
            "backups",
            "backup"
        )
    )

config = {
    "agent": {
        "region": region
    },
    "logs": {
        "logs_collected": {
            "files": {
                "collect_list": logs
            }
        }
    }
}

with open(
    "/opt/aws/amazon-cloudwatch-agent/etc/agent.json", "w"
) as f:
    json.dump(config, f, indent=2)
PY

/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
  -a fetch-config \
  -m ec2 \
  -s \
  -c "file:$CONFIG_DIR/agent.json"

systemctl enable amazon-cloudwatch-agent
systemctl is-active amazon-cloudwatch-agent