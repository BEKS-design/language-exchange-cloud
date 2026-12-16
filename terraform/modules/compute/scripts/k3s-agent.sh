#!/bin/bash
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get install -y curl unzip ca-certificates

curl -fsSL https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip -o /tmp/awscliv2.zip
unzip -q /tmp/awscliv2.zip -d /tmp
/tmp/aws/install

TOKEN=""

for attempt in $(seq 1 60); do
  if TOKEN=$(aws secretsmanager get-secret-value \
    --region "${aws_region}" \
    --secret-id "${k3s_token_secret_name}" \
    --query SecretString \
    --output text 2>/dev/null); then
    if [ -n "$TOKEN" ] && [ "$TOKEN" != "None" ]; then
      break
    fi
  fi

  sleep 15
done

if [ -z "$TOKEN" ] || [ "$TOKEN" = "None" ]; then
  echo "Failed to retrieve k3s agent token"
  exit 1
fi

curl -fsSL https://get.k3s.io -o /tmp/install-k3s.sh

K3S_URL="https://${k3s_server_ip}:6443" \
K3S_TOKEN="$TOKEN" \
INSTALL_K3S_EXEC="agent --node-label workload=application" \
sh /tmp/install-k3s.sh

unset TOKEN

systemctl enable k3s-agent
systemctl is-active k3s-agent